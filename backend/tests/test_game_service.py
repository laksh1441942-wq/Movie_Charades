"""Random-frame game flow: selection, answer validation, and scoring."""

import pytest
from fastapi import HTTPException
from sqlalchemy.orm import Session

from app.models import Game, MovieFrame
from app.services import game_service


def serve(db: Session, game_id: str, difficulty: str | None = None):
    return game_service.next_question(db, game_id, difficulty=difficulty).question


def answer_with_title(db: Session, game_id: str, frame, title: str, response_time: float = 2.0):
    return game_service.submit_answer(
        db,
        game_id=game_id,
        frame_id=frame.frame_id,
        answer=title,
        response_time=response_time,
    )


def answer_correctly(db: Session, game_id: str, frame, response_time: float = 2.0):
    movie_frame = db.get(MovieFrame, frame.frame_id)
    return answer_with_title(db, game_id, frame, movie_frame.movie.title, response_time)


def answer_wrongly(db: Session, game_id: str, frame, response_time: float = 2.0):
    return answer_with_title(db, game_id, frame, "not the movie", response_time)


class TestStartGame:
    def test_creates_an_active_game_with_frames(self, db: Session, sample_frames):
        result = game_service.start_game(db)
        game = db.get(Game, result.game_id)

        assert result.game_id
        assert result.total_questions == len(sample_frames)
        assert result.time_limit == 0
        assert game is not None
        assert game.status == "active"
        assert game.score == 0

    def test_rejects_start_when_frame_library_is_empty(self, db: Session):
        with pytest.raises(HTTPException) as error:
            game_service.start_game(db)
        assert error.value.status_code == 409
        assert "No movie frames" in error.value.detail


class TestNextFrame:
    def test_returns_image_payload_without_movie_title(self, db: Session, sample_frames):
        game = game_service.start_game(db)
        frame = serve(db, game.game_id)

        assert frame.question_number == 1
        assert frame.total_questions == len(sample_frames)
        assert frame.image_url.startswith("/static/frames/")
        assert "movie" not in frame.model_dump()

    def test_never_repeats_a_frame_in_one_game(self, db: Session, sample_frames):
        game = game_service.start_game(db)
        seen = []

        for _ in range(len(sample_frames)):
            frame = serve(db, game.game_id)
            assert frame is not None
            seen.append(frame.frame_id)
            answer_correctly(db, game.game_id, frame)

        assert len(seen) == len(set(seen))

    def test_stops_when_the_frame_pool_runs_out(self, db: Session, sample_frames):
        game = game_service.start_game(db)
        for _ in sample_frames:
            answer_correctly(db, game.game_id, serve(db, game.game_id))

        result = game_service.next_question(db, game.game_id)
        assert result.has_next is False
        assert result.question is None
        assert result.message == "All frames answered"

    def test_difficulty_filter_is_respected(self, db: Session, sample_frames):
        game = game_service.start_game(db)
        frame = game_service.next_question(db, game.game_id, difficulty="expert").question
        assert frame.difficulty == "expert"

    def test_unknown_game_raises_404(self, db: Session):
        with pytest.raises(HTTPException) as error:
            game_service.next_question(db, "nope")
        assert error.value.status_code == 404
        assert "not found" in error.value.detail


class TestSubmitAnswer:
    def test_correct_movie_title_awards_points(self, db: Session, sample_frames):
        game = game_service.start_game(db)
        frame = serve(db, game.game_id)
        result = answer_correctly(db, game.game_id, frame)

        assert result.correct is True
        assert result.correct_text
        assert result.points > 0
        assert result.score == result.points
        assert result.streak == 1

    def test_wrong_title_awards_nothing_and_resets_streak(self, db: Session, sample_frames):
        game = game_service.start_game(db)
        first = serve(db, game.game_id)
        answer_correctly(db, game.game_id, first)
        second = serve(db, game.game_id)
        answer_correctly(db, game.game_id, second)
        assert db.get(Game, game.game_id).streak == 2

        result = answer_wrongly(db, game.game_id, serve(db, game.game_id))
        assert result.correct is False
        assert result.points == 0
        assert result.streak == 0

    def test_answer_matching_ignores_case_and_extra_spaces(self, db: Session, sample_frames):
        game = game_service.start_game(db)
        frame = serve(db, game.game_id)
        title = db.get(MovieFrame, frame.frame_id).movie.title
        result = answer_with_title(db, game.game_id, frame, f"  {title.upper()}  ")
        assert result.correct is True

    def test_streak_bonus_raises_the_score(self, db: Session, sample_frames):
        game = game_service.start_game(db)
        points = []
        for _ in range(3):
            frame = serve(db, game.game_id, difficulty="easy")
            points.append(answer_correctly(db, game.game_id, frame, response_time=4.0).points)
        assert points == [160, 160, 176]

    def test_best_streak_survives_a_mistake(self, db: Session, sample_frames):
        game = game_service.start_game(db)
        for _ in range(2):
            answer_correctly(db, game.game_id, serve(db, game.game_id))
        answer_wrongly(db, game.game_id, serve(db, game.game_id))
        for _ in range(2):
            answer_correctly(db, game.game_id, serve(db, game.game_id))

        game_row = db.get(Game, game.game_id)
        assert game_row.best_streak == 2
        assert game_row.streak == 2

    def test_answering_twice_is_rejected(self, db: Session, sample_frames):
        game = game_service.start_game(db)
        frame = serve(db, game.game_id)
        answer_correctly(db, game.game_id, frame)

        with pytest.raises(HTTPException) as error:
            answer_correctly(db, game.game_id, frame)
        assert error.value.status_code == 409
        assert "already been answered" in error.value.detail

    def test_answering_a_frame_that_was_never_served_is_rejected(
        self, db: Session, sample_frames
    ):
        game = game_service.start_game(db)
        with pytest.raises(HTTPException) as error:
            game_service.submit_answer(
                db,
                game_id=game.game_id,
                frame_id=sample_frames[0].id,
                answer="A movie",
                response_time=2.0,
            )
        assert error.value.status_code == 404
        assert "not served" in error.value.detail

    def test_response_time_is_clamped(self, db: Session, sample_frames):
        game = game_service.start_game(db)
        frame = serve(db, game.game_id, difficulty="easy")
        result = answer_correctly(db, game.game_id, frame, response_time=9999)
        assert result.points == 100
        assert result.score == 100


class TestFinishGame:
    def test_summary_matches_the_answers(self, db: Session, sample_frames):
        game = game_service.start_game(db)
        answer_correctly(db, game.game_id, serve(db, game.game_id))
        answer_correctly(db, game.game_id, serve(db, game.game_id))
        answer_wrongly(db, game.game_id, serve(db, game.game_id))

        result = game_service.finish_game(db, game.game_id)
        assert result.correct == 2
        assert result.wrong == 1
        assert result.total == len(sample_frames)
        assert result.accuracy == 66.7
        assert result.best_streak == 2
        assert result.score > 0

    def test_finish_is_idempotent(self, db: Session, sample_frames):
        game = game_service.start_game(db)
        first = game_service.finish_game(db, game.game_id)
        second = game_service.finish_game(db, game.game_id)
        assert first.score == second.score
        assert db.get(Game, game.game_id).status == "finished"

    def test_no_more_frames_after_finishing(self, db: Session, sample_frames):
        game = game_service.start_game(db)
        game_service.finish_game(db, game.game_id)
        result = game_service.next_question(db, game.game_id)
        assert result.has_next is False
        assert "already finished" in result.message

    def test_answering_after_finishing_is_rejected(self, db: Session, sample_frames):
        game = game_service.start_game(db)
        frame = serve(db, game.game_id)
        game_service.finish_game(db, game.game_id)

        with pytest.raises(HTTPException) as error:
            answer_correctly(db, game.game_id, frame)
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
