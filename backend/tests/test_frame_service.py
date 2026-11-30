"""Random frame selection and answer-safe clue payloads."""

import pytest
from sqlalchemy.orm import Session

from app.models import FrameGameAnswer, Game
from app.services import frame_service


class TestSelectFrame:
    def test_returns_none_for_an_empty_library(self, db: Session):
        assert frame_service.select_frame(db) is None

    def test_selects_from_active_frames(self, db: Session, sample_frames):
        frame = frame_service.select_frame(db)
        assert frame.id in {entry.id for entry in sample_frames}

    def test_filters_by_difficulty(self, db: Session, sample_frames):
        for _ in range(10):
            frame = frame_service.select_frame(db, difficulty="expert")
            assert frame.difficulty == "expert"

    def test_excludes_frames_already_seen(self, db: Session, sample_frames):
        excluded = {entry.id for entry in sample_frames}
        assert frame_service.select_frame(db, exclude_frame_ids=excluded) is None

    def test_random_selection_can_return_different_frames(self, db: Session, sample_frames):
        selected = {frame_service.select_frame(db).id for _ in range(40)}
        assert len(selected) > 1


class TestFramePayload:
    def test_includes_image_but_never_movie_answer(self, db: Session, sample_frames):
        frame = frame_service.select_frame(db)
        payload = frame_service.build_frame_question(
            frame,
            question_number=2,
            total_questions=10,
        )
        values = payload.model_dump()
        assert values["frame_id"] == frame.id
        assert values["image_url"] == f"/static/{frame.image_path}"
        assert values["question_number"] == 2
        assert "movie" not in values
        assert frame.movie.title not in str(values)
        assert values["title_hint"] is None

    @pytest.mark.parametrize(
        ("title", "expected"),
        [
            ("Dune", "_ _ _ _"),
            ("3 Idiots", "_   _ _ _ _ _ _"),
        ],
    )
    def test_builds_masked_title_hint(self, title: str, expected: str):
        assert frame_service.build_title_hint(title) == expected

    def test_adds_title_hint_only_when_requested(self, db: Session, sample_frames):
        frame = sample_frames[0]
        payload = frame_service.build_frame_question(
            frame,
            question_number=1,
            total_questions=10,
            include_title_hint=True,
        )

        assert payload.title_hint == "_   _ _ _ _ _ _"
        assert frame.movie.title not in payload.title_hint


class TestServedFrames:
    @pytest.fixture
    def game(self, db: Session):
        game = Game(id="frame-selection-game", total_questions=10, status="active")
        db.add(game)
        db.commit()
        return game

    def test_empty_for_new_game(self, db: Session, game):
        assert frame_service.already_served_frame_ids(db, game.id) == set()

    def test_returns_frames_served_in_game(self, db: Session, game, sample_frames):
        frame = sample_frames[0]
        db.add(FrameGameAnswer(game_id=game.id, frame_id=frame.id))
        db.commit()
        assert frame_service.already_served_frame_ids(db, game.id) == {frame.id}
