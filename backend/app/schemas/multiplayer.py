"""Request and response models for room-based multiplayer games."""

from datetime import datetime

from pydantic import BaseModel, Field

from app.schemas.question import QuestionOut


class RoomCreateIn(BaseModel):
    player_name: str = Field(..., min_length=1, max_length=32)


class RoomJoinIn(BaseModel):
    player_name: str = Field(..., min_length=1, max_length=32)


class RoomStartIn(BaseModel):
    player_token: str = Field(..., min_length=36, max_length=36)


class RoomGuessIn(BaseModel):
    guess: str = Field(..., min_length=1, max_length=255)


class RoomCredentialsOut(BaseModel):
    room_code: str
    player_token: str
    player_name: str
    is_host: bool


class RoomPlayerOut(BaseModel):
    player_name: str
    score: int
    is_host: bool
    points_this_round: int = 0


class RoomChatMessageOut(BaseModel):
    player_name: str
    text: str
    is_correct: bool
    points_awarded: int
    created_at: datetime


class RoomStateOut(BaseModel):
    room_code: str
    status: str
    phase: str
    players: list[RoomPlayerOut]
    leaderboard: list[RoomPlayerOut]
    round_number: int
    total_rounds: int
    question: QuestionOut | None
    time_remaining: int
    chat: list[RoomChatMessageOut]
    correct_title: str | None
    round_scores: list[RoomPlayerOut]


class RoomGuessOut(BaseModel):
    correct: bool
    points_awarded: int
    message: str
