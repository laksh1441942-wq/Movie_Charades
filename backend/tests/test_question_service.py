"""Question selection: filters, duplicate prevention, safe payloads."""

import pytest
from sqlalchemy.orm import Session

from app.models import Question
from app.services import question_service


class TestSelectQuestion:
    def test_returns_none_when_pool_is_empty(self, db: Session):
        assert question_service.select_question(db) is None

    def test_returns_a_question_when_pool_has_data(self, db: Session, sample_questions):
        assert question_service.select_question(db) is not None

    def test_filters_by_difficulty(self, db: Session, sample_questions):
        for _ in range(20):
            question = question_service.select_question(db, difficulty="expert")
            assert question.difficulty == "expert"

    def test_unknown_difficulty_returns_none(self, db: Session, sample_questions):
        assert question_service.select_question(db, difficulty="impossible") is None

    def test_excluded_questions_are_not_returned(self, db: Session, sample_questions):
        all_ids = [q.id for q in sample_questions]
        question = question_service.select_question(db, exclude_question_ids=set(all_ids))
        assert question is None

    def test_exclusion_still_allows_the_remainder(self, db: Session, sample_questions):
        excluded = {sample_questions[0].id, sample_questions[1].id}
        for _ in range(20):
            question = question_service.select_question(db, exclude_question_ids=excluded)
            assert question.id not in excluded

    def test_random_selection_is_not_always_the_first_row(self, db: Session, sample_questions):
        picked = {
            question_service.select_question(db).id for _ in range(40)
        }
        assert len(picked) > 1


class TestShuffledOptions:
    def test_contains_every_index_once(self, sample_questions):
        for question in sample_questions:
            order = question_service.shuffled_options(question)
            assert sorted(order) == [0, 1, 2, 3]

    def test_varies_between_calls(self, sample_questions):
        question = sample_questions[0]
        orders = {tuple(question_service.shuffled_options(question)) for _ in range(30)}
        assert len(orders) > 1


class TestBuildQuestionOut:
    def test_does_not_leak_the_answer(self, db: Session, sample_questions):
        question = question_service.select_question(db)
        order = question_service.shuffled_options(question)
        payload = question_service.build_question_out(
            question, question_number=1, total_questions=10, option_order=order
        )

        assert len(payload.options) == 4
        assert "correct_option" not in payload.model_dump()
        assert "correct_text" not in payload.model_dump()
        assert set(payload.model_dump().keys()) == {
            "question_id",
            "dialogue_id",
            "audio_url",
            "options",
            "difficulty",
            "category",
            "question_number",
            "total_questions",
            "time_limit",
        }

    def test_options_follow_the_given_order(self, db: Session, sample_questions):
        question = question_service.select_question(db)
        order = question_service.shuffled_options(question)
        payload = question_service.build_question_out(
            question, question_number=1, total_questions=10, option_order=order
        )
        assert payload.options == [question.options[i] for i in order]

    def test_includes_audio_url_and_position(self, db: Session, sample_questions):
        question = sample_questions[0]
        payload = question_service.build_question_out(
            question,
            question_number=3,
            total_questions=10,
            option_order=[0, 1, 2, 3],
        )
        assert payload.audio_url == question.dialogue.audio_url
        assert payload.question_number == 3
        assert payload.total_questions == 10


class TestAlreadyAsked:
    def test_empty_for_new_game(self, db: Session, sample_questions):
        assert question_service.already_asked_question_ids(db, "brand-new") == set()

    def test_returns_served_question_ids(self, db: Session, sample_questions, started_game):
        from app.models import GameAnswer

        db.add_all(
            [
                GameAnswer(game_id=started_game.id, question_id=sample_questions[0].id),
                GameAnswer(game_id=started_game.id, question_id=sample_questions[1].id),
            ]
        )
        db.commit()

        asked = question_service.already_asked_question_ids(db, started_game.id)
        assert asked == {sample_questions[0].id, sample_questions[1].id}


@pytest.fixture
def started_game(db: Session):
    from app.models import Game

    game = Game(id="selection-test-game", total_questions=10, status="active")
    db.add(game)
    db.commit()
    return game


class TestQuestionModel:
    def test_options_are_in_storage_order(self, sample_questions):
        question = sample_questions[0]
        assert question.options == ["3 Idiots", "Dangal", "PK", "Inception"]
        assert question.correct_text() == "3 Idiots"

    def test_correct_text_follows_correct_option(self, sample_questions):
        for question in sample_questions:
            assert question.correct_text() == question.options[question.correct_option - 1]

    def test_correct_text_can_be_any_option(self, sample_questions):
        # correct_option = 3 on the third question, and it is not always 1.
        assert sample_questions[2].correct_text() == "3 Idiots"
        assert sample_questions[2].correct_option == 3