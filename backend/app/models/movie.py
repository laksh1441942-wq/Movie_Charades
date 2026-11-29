"""Movie model. Metadata comes from TMDB when the import script runs."""

from sqlalchemy import Float, ForeignKey, Integer, String, Text
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base


class Movie(Base):
    __tablename__ = "movies"

    id: Mapped[int] = mapped_column(primary_key=True)
    tmdb_id: Mapped[int | None] = mapped_column(Integer, unique=True, nullable=True, index=True)
    title: Mapped[str] = mapped_column(String(255), nullable=False)
    original_title: Mapped[str | None] = mapped_column(String(255))
    release_date: Mapped[str | None] = mapped_column(String(20))
    language: Mapped[str | None] = mapped_column(String(10))
    overview: Mapped[str | None] = mapped_column(Text)
    genre: Mapped[str | None] = mapped_column(String(120))
    poster_url: Mapped[str | None] = mapped_column(String(500))
    backdrop_url: Mapped[str | None] = mapped_column(String(500))
    cast: Mapped[str | None] = mapped_column(String(500))
    rating: Mapped[float | None] = mapped_column(Float)

    dialogues: Mapped[list["Dialogue"]] = relationship(  # noqa: F821
        back_populates="movie",
        cascade="all, delete-orphan",
    )
    frames: Mapped[list["MovieFrame"]] = relationship(  # noqa: F821
        back_populates="movie",
        cascade="all, delete-orphan",
    )

    @property
    def year(self) -> str | None:
        return self.release_date[:4] if self.release_date else None