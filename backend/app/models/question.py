"""Question model: a four-option multiple choice question built on a dialogue."""

from sqlalchemy import ForeignKey, Integer, String
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base


class Question(Base):
    __tablename__ = "questions"

    id: Mapped[int] = mapped_column(primary_key=True)
    dialogue_id: Mapped[int] = mapped_column(
        ForeignKey("dialogues.id", ondelete="CASCADE"), nullable=False, index=True
    )
    difficulty: Mapped[str] = mapped_column(String(20), default="medium", index=True)
    category: Mapped[str | None] = mapped_column(String(80), index=True)

    option_1: Mapped[str] = mapped_column(String(255), nullable=False)
    option_2: Mapped[str] = mapped_column(String(255), nullable=False)
    option_3: Mapped[str] = mapped_column(String(255), nullable=False)
    option_4: Mapped[str] = mapped_column(String(255), nullable=False)

    # 1-4, never sent to the client before the player answers.
    correct_option: Mapped[int] = mapped_column(Integer, nullable=False)

    dialogue: Mapped["Dialogue"] = relationship(back_populates="questions")  # noqa: F821

    @property
    def options(self) -> list[str]:
        """All four options in their natural order."""
        return [self.option_1, self.option_2, self.option_3, self.option_4]

    def correct_text(self) -> str:
        """Title text of the correct option."""
        return self.options[self.correct_option - 1]