"""Question schemas.

`QuestionOut` deliberately has no correct answer field. The client only learns
the answer after submitting, via `AnswerResultOut`.
"""

from pydantic import BaseModel, Field


class QuestionOut(BaseModel):
    question_id: int = Field(..., description="Unique id of the question to answer.")
    dialogue_id: int = Field(..., description="Id of the dialogue the audio belongs to.")
    audio_url: str = Field(..., description="URL of the audio clip to play.")
    options: list[str] = Field(..., description="Four movie titles, in a random order.")
    difficulty: str = Field(..., description="easy | medium | hard | expert")
    category: str | None = Field(None, description="Optional grouping, e.g. 'bollywood'.")
    question_number: int = Field(..., description="1-based position of this question in the game.")
    total_questions: int = Field(..., description="How many questions this game has.")
    time_limit: int = Field(..., description="Seconds allowed to answer.")


class NextQuestionOut(BaseModel):
    question: QuestionOut | None = Field(None, description="Null when the game is finished.")
    has_next: bool = Field(..., description="False when no questions remain.")
    message: str | None = Field(None, description="Why there is no next question.")