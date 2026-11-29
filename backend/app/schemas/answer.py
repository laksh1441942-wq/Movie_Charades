"""Answer request / response schemas."""

from pydantic import BaseModel, Field


class AnswerIn(BaseModel):
    frame_id: int = Field(..., description="Frame being answered.")
    answer: str = Field("", max_length=255, description="Movie title entered by the player.")
    response_time: float = Field(
        0, ge=0, description="Time taken to answer, in seconds."
    )


class AnswerResultOut(BaseModel):
    correct: bool = Field(..., description="Whether the movie title was correct.")
    correct_text: str = Field(..., description="Movie title of the correct answer.")
    points: int = Field(..., description="Points earned for this answer.")
    score: int = Field(..., description="Total score after this answer.")
    streak: int = Field(..., description="Current streak after this answer.")
    explanation: str | None = Field(None, description="Optional answer explanation.")