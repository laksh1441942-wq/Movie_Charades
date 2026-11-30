"""Solo game lifecycle for random movie-frame rounds."""

import uuid
from datetime import datetime, timezone

from fastapi import HTTPException, status
from sqlalchemy import func, select
from sqlalchemy.orm import Session, selectinload

from app.config import settings
from app.models import FrameGameAnswer, Game, MovieFrame
from app.schemas.answer import AnswerResultOut
from app.schemas.game import GameFinishOut, GameStartOut
from app.schemas.question import NextQuestionOut
from app.services import frame_service, scoring_service
from app.utils.helpers import clamp


def start_game(db: Session) -> GameStartOut:
    """Create a fresh game if the frame library has playable content."""
    frame_count = db.execute(
        select(func.count(MovieFrame.id)).where(MovieFrame.is_active.is_(True))
    ).scalar() or 0
    if frame_count == 0:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="No movie frames are available. Add licensed frames to the frame library first.",
        )

    game = Game(
        id=str(uuid.uuid4()),
        total_questions=min(settings.questions_per_game, frame_count),
        status="active",
    )
    db.add(game)
    db.commit()

    return GameStartOut(
        game_id=game.id,
        total_questions=game.total_questions,
        time_limit=0,
    )


def get_active_game(db: Session, game_id: str) -> Game:
    game = db.get(Game, game_id)
    if game is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Game '{game_id}' not found",
        )
    return game


def next_question(db: Session, game_id: str, difficulty: str | None = None) -> NextQuestionOut:
    game = get_active_game(db, game_id)

    if game.status != "active":
        return NextQuestionOut(question=None, has_next=False, message="Game already finished")

    if game.question_number >= game.total_questions:
        finish_game(db, game_id)
        return NextQuestionOut(question=None, has_next=False, message="All frames answered")

    asked = frame_service.already_served_frame_ids(db, game_id)
    frame = frame_service.select_frame(
        db, exclude_frame_ids=asked, difficulty=difficulty
    )
    if frame is None:
        finish_game(db, game_id)
        return NextQuestionOut(
            question=None,
            has_next=False,
            message="No more unused movie frames are available",
        )

    payload = frame_service.build_frame_question(
        frame,
        question_number=game.question_number + 1,
        total_questions=game.total_questions,
        include_title_hint=True,
    )
    db.add(FrameGameAnswer(game_id=game.id, frame_id=frame.id))
    db.commit()

    return NextQuestionOut(question=payload, has_next=True, message=None)


def submit_answer(
    db: Session,
    *,
    game_id: str,
    frame_id: int,
    answer: str,
    response_time: float,
) -> AnswerResultOut:
    game = get_active_game(db, game_id)

    if game.status != "active":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Game is already finished",
        )

    served = db.execute(
        select(FrameGameAnswer)
        .options(selectinload(FrameGameAnswer.frame).selectinload(MovieFrame.movie))
        .where(FrameGameAnswer.game_id == game_id, FrameGameAnswer.frame_id == frame_id)
        .limit(1)
    ).scalar_one_or_none()

    if served is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Frame was not served in this game",
        )
    if served.is_correct is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Frame has already been answered",
        )

    normalized_answer = " ".join(answer.casefold().strip().split())
    correct_title = served.frame.movie.title
    correct = bool(normalized_answer) and normalized_answer == " ".join(
        correct_title.casefold().split()
    )

    if correct:
        game.streak += 1
        game.best_streak = max(game.best_streak, game.streak)
        game.correct_answers += 1
    else:
        game.streak = 0
        game.wrong_answers += 1

    safe_response_time = clamp(response_time, 0, float(settings.default_time_limit))
    points = scoring_service.calculate_points(
        difficulty=served.frame.difficulty,
        time_limit=settings.default_time_limit,
        response_time=safe_response_time,
        streak=game.streak,
        correct=correct,
    )

    game.score += points
    game.question_number += 1
    served.answer_text = answer.strip()[:255]
    served.is_correct = correct
    served.response_time = safe_response_time
    served.points_awarded = points
    db.commit()

    return AnswerResultOut(
        correct=correct,
        correct_text=correct_title,
        points=points,
        score=game.score,
        streak=game.streak,
        explanation=None,
    )


def finish_game(db: Session, game_id: str) -> GameFinishOut:
    game = get_active_game(db, game_id)

    if game.status == "active":
        game.status = "finished"
        game.finished_at = datetime.now(timezone.utc)
        db.commit()

    return GameFinishOut(
        game_id=game.id,
        score=game.score,
        correct=game.correct_answers,
        wrong=game.wrong_answers,
        total=game.total_questions,
        accuracy=game.accuracy,
        best_streak=game.best_streak,
    )


def best_score(db: Session) -> dict:
    best = db.execute(
        select(func.max(Game.score)).where(Game.status == "finished")
    ).scalar()
    finished = db.execute(
        select(func.count(Game.id)).where(Game.status == "finished")
    ).scalar()
    return {"best_score": best or 0, "games_played": finished or 0}
