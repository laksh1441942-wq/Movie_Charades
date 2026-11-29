"""A licensed still frame used as a movie-guessing round."""

from typing import TYPE_CHECKING

from sqlalchemy import Boolean, ForeignKey, Integer, String, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base

if TYPE_CHECKING:
    from app.models.movie import Movie


class MovieFrame(Base):
    __tablename__ = "movie_frames"
    __table_args__ = (UniqueConstraint("image_path"),)

    id: Mapped[int] = mapped_column(primary_key=True)
    movie_id: Mapped[int] = mapped_column(
        ForeignKey("movies.id", ondelete="CASCADE"), nullable=False, index=True
    )
    image_path: Mapped[str] = mapped_column(String(1000), nullable=False)
    license_name: Mapped[str] = mapped_column(String(120), nullable=False)
    source_url: Mapped[str | None] = mapped_column(String(1000))
    attribution: Mapped[str | None] = mapped_column(String(500))
    source_timestamp_ms: Mapped[int | None] = mapped_column(Integer)
    difficulty: Mapped[str] = mapped_column(String(20), default="medium", index=True)
    category: Mapped[str | None] = mapped_column(String(80), index=True)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)

    movie: Mapped["Movie"] = relationship(back_populates="frames")


class FrameGameAnswer(Base):
    __tablename__ = "frame_game_answers"
    __table_args__ = (UniqueConstraint("game_id", "frame_id"),)

    id: Mapped[int] = mapped_column(primary_key=True)
    game_id: Mapped[str] = mapped_column(
        ForeignKey("games.id", ondelete="CASCADE"), nullable=False, index=True
    )
    frame_id: Mapped[int] = mapped_column(
        ForeignKey("movie_frames.id", ondelete="CASCADE"), nullable=False
    )
    answer_text: Mapped[str | None] = mapped_column(String(255))
    is_correct: Mapped[bool | None] = mapped_column(Boolean)
    response_time: Mapped[float | None] = mapped_column()
    points_awarded: Mapped[int | None] = mapped_column(Integer)

    frame: Mapped[MovieFrame] = relationship()
