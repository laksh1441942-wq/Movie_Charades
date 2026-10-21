"""Game session schemas."""

from pydantic import BaseModel, Field


class GameStartOut(BaseModel):
    game_id: str = Field(..., description="Opaque id of the new game session.")
    total_questions: int = Field(..., description="Questions in this game.")
    time_limit: int = Field(..., description="Default seconds per question.")


class GameFinishIn(BaseModel):
    game_id: str = Field(..., description="Game session to close.")


class GameFinishOut(BaseModel):
    game_id: str
    score: int
    correct: int
    wrong: int
    total: int
    accuracy: float = Field(..., description="Correct answers as a percentage, e.g. 80.0")
    best_streak: int