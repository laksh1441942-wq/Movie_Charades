"""Game session models.

Game          -> one play-through (score, streak, start/finish time).
GameAnswer    -> one row per question served in that game.

A GameAnswer row is created as soon as a question is served, so the row doubles
as the "questions already asked in this game" list that question_service uses to
avoid duplicates. Fields that depend on the player's answer stay NULL until then.
"""

from datetime import datetime

from sqlalchemy import Boolean, DateTime, Float, ForeignKey, Integer, String, func
from sqlalchemy.types import JSON
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base


class Game(Base):
    __tablename__ = "games"

    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    total_questions: Mapped[int] = mapped_column(Integer, default=10)
    question_number: Mapped[int] = mapped_column(Integer, default=0)

    score: Mapped[int] = mapped_column(Integer, default=0)
    streak: Mapped[int] = mapped_column(Integer, default=0)
    best_streak: Mapped[int] = mapped_column(Integer, default=0)
    correct_answers: Mapped[int] = mapped_column(Integer, default=0)
    wrong_answers: Mapped[int] = mapped_column(Integer, default=0)

    status: Mapped[str] = mapped_column(String(20), default="active")  # active | finished
    started_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    finished_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))

    answers: Mapped[list["GameAnswer"]] = relationship(
        back_populates="game", cascade="all, delete-orphan"
    )

    @property
    def accuracy(self) -> float:
        answered = self.correct_answers + self.wrong_answers
        if answered == 0:
            return 0.0
        return round(self.correct_answers / answered * 100, 1)


class GameAnswer(Base):
    __tablename__ = "game_answers"

    id: Mapped[int] = mapped_column(primary_key=True)
    game_id: Mapped[str] = mapped_column(
        ForeignKey("games.id", ondelete="CASCADE"), nullable=False, index=True
    )
    question_id: Mapped[int] = mapped_column(
        ForeignKey("questions.id", ondelete="CASCADE"), nullable=False
    )

    # Option display order used when the question was served: a list of stored
    # option indexes (0-3). Needed to map the client's 1-4 pick back to storage.
    option_order: Mapped[list[int] | None] = mapped_column(JSON)

    # Filled in when the player answers.
    selected_option: Mapped[int | None] = mapped_column(Integer)
    is_correct: Mapped[bool | None] = mapped_column(Boolean)
    response_time: Mapped[float | None] = mapped_column(Float)
    points_awarded: Mapped[int | None] = mapped_column(Integer)

    game: Mapped["Game"] = relationship(back_populates="answers")
    question: Mapped["Question"] = relationship()  # noqa: F821