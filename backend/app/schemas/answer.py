"""Answer request / response schemas."""

from pydantic import BaseModel, Field


class AnswerIn(BaseModel):
    question_id: int = Field(..., description="Question being answered.")
    selected_option: int = Field(
        ...,
        ge=0,
        le=4,
        description=(
            "Chosen option index (1-4). Send 0 when the player let the timer run out: "
            "it is always graded wrong."
        ),
    )
    response_time: float = Field(
        ..., ge=0, description="Seconds the player took, measured by the client."
    )


class AnswerResultOut(BaseModel):
    correct: bool = Field(..., description="Whether the selected option was right.")
    correct_option: int = Field(..., description="Index of the correct option (1-4).")
    correct_text: str = Field(..., description="Movie title of the correct option.")
    points: int = Field(..., description="Points earned for this answer.")
    score: int = Field(..., description="Total score after this answer.")
    streak: int = Field(..., description="Current streak after this answer.")
    explanation: str | None = Field(None, description="Dialogue text / movie hint.")