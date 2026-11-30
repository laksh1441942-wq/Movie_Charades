"""Schemas for image-frame guessing rounds."""

from pydantic import BaseModel, Field


class QuestionOut(BaseModel):
    frame_id: int = Field(..., description="Unique id of the frame to answer.")
    image_url: str = Field(..., description="URL of the movie frame clue.")
    title_hint: str | None = Field(
        None, description="Masked movie title hint; never includes the movie title."
    )
    license_name: str = Field(..., description="License or rights basis for the still.")
    attribution: str | None = Field(None, description="Required credit for the still, if any.")
    source_url: str | None = Field(None, description="Source or license details URL.")
    difficulty: str = Field(..., description="easy | medium | hard | expert")
    category: str | None = Field(None, description="Optional grouping, e.g. 'bollywood'.")
    question_number: int = Field(..., description="1-based position of this question in the game.")
    total_questions: int = Field(..., description="How many questions this game has.")
    time_limit: int = Field(0, description="Zero means unlimited time.")


class NextQuestionOut(BaseModel):
    question: QuestionOut | None = Field(None, description="Null when the game is finished.")
    has_next: bool = Field(..., description="False when no questions remain.")
    message: str | None = Field(None, description="Why there is no next question.")