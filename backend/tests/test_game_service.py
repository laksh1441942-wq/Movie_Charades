"""Game flow: answer validation, scoring, streaks, duplicate prevention."""

import pytest
from fastapi import HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import Game, GameAnswer, Question
from app.services import game_service


def serve(db: Session, game_id: str, difficulty: str | None = None):
    """Serve a question and return the payload the client would receive."""
    return game_service.next_question(db, game_id, difficulty=difficulty).question


def pick_correct(db: Session, game_id: str, question) -> int:
    """Find which displayed option (1-4) is the right one for this game.

    The backend shuffles options, so the client's pick has to be translated
    back through the stored option order. This mirrors what a player who knows
    the answer would tap.
    """
    order = db.execute(
        select(GameAnswer.option_order).where(
            GameAnswer.game_id == game_id,
            GameAnswer.question_id == question.question_id,
        )
    ).scalar_one()

    stored_correct = db.get(Question, question.question_id).correct_option
    return order.index(stored_correct - 1) + 1


def answer_correctly(db: Session, game_id: str, question, response_time: float = 2.0):
    """Submit the right option for a served question."""
    return game_service.submit_answer(
        db,
        game_id=game_id,
        question_id=question.question_id,
        selected_option=pick_correct(db, game_id, question),
        response_time=response_time,
    )


def answer_wrongly(db: Session, game_id: str, question, response_time: float = 2.0):
    """Submit any option that is not the right one."""
    right = pick_correct(db, game_id, question)
    return game_service.submit_answer(
        db,
        game_id=game_id,
        question_id=question.question_id,
        selected_option=right % 4 + 1,
        response_time=response_time,
    )


class TestStartGame:
    def test_creates_an_active_game(self, db: Session):
        result = game_service.start_game(db)
        assert result.game_id
        assert result.total_questions == 10
        assert result.time_limit == 10

        game = db.get(Game, result.game_id)
        assert game is not None
        assert game.status == "active"
        assert game.score == 0


class TestNextQuestion:
    def test_first_question_is_question_one(self, db: Session, sample_questions):
        game = game_service.start_game(db)
        question = serve(db, game.game_id)

        assert question.question_number == 1
        assert question.total_questions == 10
        assert len(question.options) == 4
        assert "correct_option" not in question.model_dump()

    def test_never_repeats_a_question_in_one_game(self, db: Session, sample_questions):
        game = game_service.start_game(db)
        seen = []

        for _ in range(len(sample_questions)):
            question = serve(db, game.game_id)
            assert question is not None
            seen.append(question.question_id)
            # Mark it answered so the pool shrinks like a real game.
            game_service.submit_answer(
                db, game_id=game.game_id, question_id=question.question_id,
                selected_option=1, response_time=2.0,
            )

        assert len(seen) == len(set(seen)), "A question was served twice"

    def test_stops_when_the_pool_runs_out(self, db: Session, sample_questions):
        game = game_service.start_game(db)

        for _ in range(len(sample_questions)):
            question = serve(db, game.game_id)
            assert question is not None
            answer_correctly(db, game.game_id, question)

        result = game_service.next_question(db, game.game_id)
        assert result.has_next is False
        assert result.question is None
        assert "No questions left" in result.message

    def test_difficulty_filter_is_respected(self, db: Session, sample_questions):
        game = game_service.start_game(db)
        question = game_service.next_question(db, game.game_id, difficulty="expert").question
        assert question.difficulty == "expert"

    def test_unknown_game_raises_404(self, db: Session):
        with pytest.raises(HTTPException) as error:
            game_service.next_question(db, "nope")
        assert error.value.status_code == 404
        assert "not found" in error.value.detail


class TestSubmitAnswer:
    def test_correct_answer_awards_points(self, db: Session, sample_questions):
        game = game_service.start_game(db)
        question = serve(db, game.game_id)

        result = answer_correctly(db, game.game_id, question)

        chosen = pick_correct(db, game.game_id, question)

        assert result.correct is True
        assert result.points > 0
        assert result.score == result.points
        assert result.streak == 1
        assert result.correct_option == chosen
        assert result.correct_text in question.options

    def test_wrong_answer_awards_nothing_and_resets_streak(self, db: Session, sample_questions):
        game = game_service.start_game(db)

        # Build a streak first.
        for _ in range(2):
            question = serve(db, game.game_id)
            answer_correctly(db, game.game_id, question)
        assert db.get(Game, game.game_id).streak == 2

        # Now answer the next one wrong.
        result = answer_wrongly(db, game.game_id, serve(db, game.game_id))

        assert result.correct is False
        assert result.points == 0
        assert result.streak == 0

    def test_streak_bonus_raises_the_score(self, db: Session, sample_questions):
        game = game_service.start_game(db)

        points = []
        for _ in range(3):
            # Pin the difficulty so the only variable is the streak multiplier.
            question = serve(db, game.game_id, difficulty="easy")
            points.append(answer_correctly(db, game.game_id, question, response_time=4.0).points)

        # 100 + 6*10 = 160 -> *1.0 -> 160, 160, 160*1.10 = 176
        assert points == [160, 160, 176], f"unexpected streak progression: {points}"

    def test_best_streak_survives_a_mistake(self, db: Session, sample_questions):
        game = game_service.start_game(db)

        for _ in range(2):
            answer_correctly(db, game.game_id, serve(db, game.game_id))

        answer_wrongly(db, game.game_id, serve(db, game.game_id))
        for _ in range(2):
            answer_correctly(db, game.game_id, serve(db, game.game_id))

        game_row = db.get(Game, game.game_id)
        assert game_row.best_streak == 2
        assert game_row.streak == 2

    def test_answering_twice_is_rejected(self, db: Session, sample_questions):
        game = game_service.start_game(db)
        question = serve(db, game.game_id)
        answer_correctly(db, game.game_id, question)

        with pytest.raises(HTTPException) as error:
            game_service.submit_answer(
                db, game_id=game.game_id, question_id=question.question_id,
                selected_option=1, response_time=2.0,
            )
        assert error.value.status_code == 409
        assert "already been answered" in error.value.detail

    def test_answering_a_question_that_was_never_served_is_rejected(self, db: Session, sample_questions):
        game = game_service.start_game(db)

        with pytest.raises(HTTPException) as error:
            game_service.submit_answer(
                db, game_id=game.game_id, question_id=sample_questions[0].id,
                selected_option=1, response_time=2.0,
            )
        assert error.value.status_code == 404
        assert "not served" in error.value.detail

    def test_timeout_option_zero_is_always_wrong(self, db: Session, sample_questions):
        game = game_service.start_game(db)
        question = serve(db, game.game_id, difficulty="easy")

        result = game_service.submit_answer(
            db, game_id=game.game_id, question_id=question.question_id,
            selected_option=0, response_time=10.0,
        )

        # 0 means "no answer"; it must never match the correct option.
        assert result.correct is False
        assert result.points == 0
        assert result.streak == 0

    def test_returned_correct_option_is_a_display_position(self, db: Session, sample_questions):
        """The answer key must be translated back through the shuffle."""
        game = game_service.start_game(db)
        question = serve(db, game.game_id)

        result = answer_wrongly(db, game.game_id, question)

        # The returned position must point at the right title on screen.
        assert question.options[result.correct_option - 1] == result.correct_text

    def test_response_time_is_clamped(self, db: Session, sample_questions):
        game = game_service.start_game(db)
        question = serve(db, game.game_id, difficulty="easy")
        result = answer_correctly(db, game.game_id, question, response_time=9999)
        # Clamped to the 10s limit, so the time bonus is zero: 100 * 1.0 * 1.0
        assert result.points == 100
        assert result.score == 100


class TestFinishGame:
    def test_summary_matches_the_answers(self, db: Session, sample_questions):
        game = game_service.start_game(db)

        answer_correctly(db, game.game_id, serve(db, game.game_id))
        answer_correctly(db, game.game_id, serve(db, game.game_id))
        answer_wrongly(db, game.game_id, serve(db, game.game_id))

        result = game_service.finish_game(db, game.game_id)

        assert result.correct == 2
        assert result.wrong == 1
        assert result.total == 10
        assert result.accuracy == 66.7
        assert result.best_streak == 2
        assert result.score > 0

    def test_finish_is_idempotent(self, db: Session, sample_questions):
        game = game_service.start_game(db)
        first = game_service.finish_game(db, game.game_id)
        second = game_service.finish_game(db, game.game_id)
        assert first.score == second.score
        assert db.get(Game, game.game_id).status == "finished"

    def test_no_more_questions_after_finishing(self, db: Session, sample_questions):
        game = game_service.start_game(db)
        game_service.finish_game(db, game.game_id)

        result = game_service.next_question(db, game.game_id)
        assert result.has_next is False
        assert "already finished" in result.message

    def test_answering_after_finishing_is_rejected(self, db: Session, sample_questions):
        game = game_service.start_game(db)
        question = serve(db, game.game_id)
        game_service.finish_game(db, game.game_id)

        with pytest.raises(HTTPException) as error:
            game_service.submit_answer(
                db, game_id=game.game_id, question_id=question.question_id,
                selected_option=1, response_time=2.0,
            )
        assert error.value.status_code == 409


class TestBestScore:
    def test_zero_when_nothing_played(self, db: Session):
        assert game_service.best_score(db) == {"best_score": 0, "games_played": 0}

    def test_highest_finished_score(self, db: Session, finished_game):
        db.add(Game(id="low", total_questions=3, status="finished", score=400))
        db.add(Game(id="active", total_questions=3, status="active", score=9999))
        db.commit()

        stats = game_service.best_score(db)
        assert stats["best_score"] == 1200
        assert stats["games_played"] == 2