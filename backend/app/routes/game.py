"""Game endpoints: /api/game/*"""

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from app.database import get_db
from app.schemas.answer import AnswerIn, AnswerResultOut
from app.schemas.game import GameFinishIn, GameFinishOut, GameStartOut
from app.schemas.question import NextQuestionOut
from app.services import game_service

router = APIRouter(prefix="/api/game", tags=["game"])


@router.post(
    "/start",
    response_model=GameStartOut,
    summary="Start a new game",
    description="Creates a game session and returns the id the client uses for the rest of the game.",
)
def start_game(db: Session = Depends(get_db)) -> GameStartOut:
    return game_service.start_game(db)


@router.get(
    "/question",
    response_model=NextQuestionOut,
    summary="Get the next question",
    description=(
        "Returns the next question for a game, including audio URL and four options. "
        "The correct answer is never included. Questions already asked in this "
        "game are excluded."
    ),
)
def get_question(
game_id: str = Query(..., description="Game session id returned by /api/game/start"),
    difficulty: str | None = Query(
        None, description="Optional filter: easy | medium | hard | expert"
    ),
    db: Session = Depends(get_db),
) -> NextQuestionOut:
    return game_service.next_question(db, game_id, difficulty=difficulty)


@router.post(
    "/answer",
    response_model=AnswerResultOut,
    summary="Submit an answer",
    description=(
        "Grades one answer and returns the outcome, points earned, running score "
        "and streak. Answering the same question twice returns a 409."
    ),
)
def submit_answer(
    payload: AnswerIn,
    game_id: str = Query(..., description="Game session id returned by /api/game/start"),
    db: Session = Depends(get_db),
) -> AnswerResultOut:
    return game_service.submit_answer(
        db,
        game_id=game_id,
        question_id=payload.question_id,
        selected_option=payload.selected_option,
        response_time=payload.response_time,
    )


@router.post(
    "/finish",
    response_model=GameFinishOut,
    summary="Finish a game",
    description="Closes the game and returns score, accuracy and best streak.",
)
def finish_game(payload: GameFinishIn, db: Session = Depends(get_db)) -> GameFinishOut:
    return game_service.finish_game(db, payload.game_id)


@router.get(
    "/stats",
    summary="Best score so far",
    description="Highest score across all finished games. Used by the home screen.",
)
def stats(db: Session = Depends(get_db)) -> dict:
    return game_service.best_score(db)