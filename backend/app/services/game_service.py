"""Game lifecycle: start, serve a question, record an answer, finish.

Routes call into this service; the service owns all game state transitions.
"""

import uuid
from datetime import datetime, timezone

from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session, selectinload

from app.config import settings
from app.models import Game, GameAnswer, Question
from app.schemas.game import GameFinishOut, GameStartOut
from app.schemas.answer import AnswerResultOut
from app.schemas.question import NextQuestionOut
from app.services import question_service, scoring_service
from app.utils.helpers import clamp


def start_game(db: Session) -> GameStartOut:
    """Create a fresh, empty game session."""
    game = Game(
        id=str(uuid.uuid4()),
        total_questions=settings.questions_per_game,
        status="active",
    )
    db.add(game)
    db.commit()

    return GameStartOut(
        game_id=game.id,
        total_questions=game.total_questions,
        time_limit=settings.default_time_limit,
    )


def get_active_game(db: Session, game_id: str) -> Game:
    """Fetch a game or raise a 404 that FastAPI turns into a clean message."""
    game = db.get(Game, game_id)
    if game is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Game '{game_id}' not found",
        )
    return game


def next_question(db: Session, game_id: str, difficulty: str | None = None) -> NextQuestionOut:
    """Serve the next question, avoiding repeats within this game."""
    game = get_active_game(db, game_id)

    if game.status != "active":
        return NextQuestionOut(question=None, has_next=False, message="Game already finished")

    if game.question_number >= game.total_questions:
        finish_game(db, game_id)
        return NextQuestionOut(question=None, has_next=False, message="All questions answered")

    asked = question_service.already_asked_question_ids(db, game_id)
    question = question_service.select_question(
        db, exclude_question_ids=asked, difficulty=difficulty
    )
    if question is None:
        # Pool exhausted (fewer questions than the game length).
        finish_game(db, game_id)
        return NextQuestionOut(
            question=None,
            has_next=False,
            message="No questions left in the pool",
        )

    option_order = question_service.shuffled_options(question)
    payload = question_service.build_question_out(
        question,
        question_number=game.question_number + 1,
        total_questions=game.total_questions,
        option_order=option_order,
    )

    # Reserve the question so it cannot be picked again in this game.
    db.add(GameAnswer(game_id=game.id, question_id=question.id, option_order=option_order))
    db.commit()

    return NextQuestionOut(question=payload, has_next=True, message=None)


def submit_answer(
    db: Session,
    *,
    game_id: str,
    question_id: int,
    selected_option: int,
    response_time: float,
) -> AnswerResultOut:
    """Grade one answer, update score/streak, and return the outcome."""
    game = get_active_game(db, game_id)

    if game.status != "active":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Game is already finished",
        )

    served = db.execute(
        select(GameAnswer)
        .options(selectinload(GameAnswer.question))
        .where(GameAnswer.game_id == game_id, GameAnswer.question_id == question_id)
        .limit(1)
    ).scalar_one_or_none()

    if served is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Question was not served in this game",
        )

    if served.selected_option is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Question has already been answered",
        )

    question: Question = served.question

    # selected_option 0 means the timer ran out with no tap: always wrong.
    timed_out = selected_option == 0
    stored_index = served.option_order[selected_option - 1] if not timed_out else -1
    correct = not timed_out and stored_index + 1 == question.correct_option

    # Streak is updated first so the streak bonus applies to this answer.
    if correct:
        game.streak += 1
        game.best_streak = max(game.best_streak, game.streak)
        game.correct_answers += 1
    else:
        game.streak = 0
        game.wrong_answers += 1

    # Trust the client's clock only loosely; a stray value should not be able
    # to manufacture an unlimited time bonus.
    safe_response_time = clamp(
        response_time, 0, float(settings.default_time_limit)
    )

    points = scoring_service.calculate_points(
        difficulty=question.difficulty,
        time_limit=settings.default_time_limit,
        response_time=safe_response_time,
        streak=game.streak,
        correct=correct,
    )

    game.score += points
    game.question_number += 1

    served.selected_option = selected_option
    served.is_correct = correct
    served.response_time = safe_response_time
    served.points_awarded = points

    db.commit()

    # The client highlights options by their display position, so convert the
    # stored answer key back through the shuffle before returning it.
    correct_display_position = served.option_order.index(question.correct_option - 1) + 1

    return AnswerResultOut(
        correct=correct,
        correct_option=correct_display_position,
        correct_text=question.correct_text(),
        points=points,
        score=game.score,
        streak=game.streak,
        explanation=question.dialogue.dialogue_text if question.dialogue else None,  # type: ignore[union-attr]
    )


def finish_game(db: Session, game_id: str) -> GameFinishOut:
    """Close a game and return the summary for the final screen."""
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
    """Highest score from any finished game, for the home screen."""
    from sqlalchemy import func

    best = db.execute(select(func.max(Game.score)).where(Game.status == "finished")).scalar()
    finished = db.execute(
        select(func.count(Game.id)).where(Game.status == "finished")
    ).scalar()

    return {"best_score": best or 0, "games_played": finished or 0}