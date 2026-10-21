"""MovieVideo model: trailer / clip / featurette metadata from KinoCheck.

Only identifiers and public URLs are stored. No video files are ever
downloaded. The video_id is unique together with the movie so re-running the
import script cannot create duplicates.
"""

from sqlalchemy import ForeignKey, Integer, String, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base


class MovieVideo(Base):
    __tablename__ = "movie_videos"
    __table_args__ = (UniqueConstraint("movie_id", "provider_video_id"),)

    id: Mapped[int] = mapped_column(primary_key=True)
    movie_id: Mapped[int] = mapped_column(
        ForeignKey("movies.id", ondelete="CASCADE"), nullable=False, index=True
    )
    provider: Mapped[str] = mapped_column(String(40), default="kinocheck")

    provider_video_id: Mapped[str] = mapped_column(String(100), nullable=False)
    title: Mapped[str | None] = mapped_column(String(300))
    type: Mapped[str] = mapped_column(String(40), index=True)  # trailer | clip | featurette
    quality: Mapped[str | None] = mapped_column(String(40))
    runtime: Mapped[int | None] = mapped_column(Integer)
    language: Mapped[str | None] = mapped_column(String(20))
    published_at: Mapped[str | None] = mapped_column(String(40))

    embed_url: Mapped[str | None] = mapped_column(String(1000))
    watch_url: Mapped[str | None] = mapped_column(String(1000))

    movie: Mapped["Movie"] = relationship()  # noqa: F821