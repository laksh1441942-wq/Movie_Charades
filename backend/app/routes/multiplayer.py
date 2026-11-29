"""Room-based multiplayer movie guessing endpoints."""

from fastapi import APIRouter, Depends, Header
from sqlalchemy.orm import Session

from app.database import get_db
from app.schemas.multiplayer import (
    RoomCreateIn,
    RoomCredentialsOut,
    RoomGuessIn,
    RoomGuessOut,
    RoomJoinIn,
    RoomStartIn,
    RoomStateOut,
)
from app.services import multiplayer_service

router = APIRouter(prefix="/api/multiplayer/rooms", tags=["multiplayer"])


@router.post("", response_model=RoomCredentialsOut)
def create_room(payload: RoomCreateIn, db: Session = Depends(get_db)) -> RoomCredentialsOut:
    return multiplayer_service.create_room(db, payload.player_name)


@router.post("/{code}/join", response_model=RoomCredentialsOut)
def join_room(
    code: str, payload: RoomJoinIn, db: Session = Depends(get_db)
) -> RoomCredentialsOut:
    return multiplayer_service.join_room(db, code, payload.player_name)


@router.post("/{code}/start", status_code=204)
def start_room(
    code: str,
    payload: RoomStartIn,
    db: Session = Depends(get_db),
) -> None:
    multiplayer_service.start_room(db, code, payload.player_token)


@router.get("/{code}", response_model=RoomStateOut)
def get_room_state(
    code: str,
    x_player_token: str = Header(..., alias="X-Player-Token"),
    db: Session = Depends(get_db),
) -> RoomStateOut:
    return multiplayer_service.room_state(db, code, x_player_token)


@router.post("/{code}/guesses", response_model=RoomGuessOut)
def submit_guess(
    code: str,
    payload: RoomGuessIn,
    x_player_token: str = Header(..., alias="X-Player-Token"),
    db: Session = Depends(get_db),
) -> RoomGuessOut:
    return multiplayer_service.submit_guess(
        db, code, x_player_token, payload.guess
    )
