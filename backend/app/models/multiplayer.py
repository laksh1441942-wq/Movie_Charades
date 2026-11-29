"""Persistent rooms, players, timed rounds, and shared guesses."""

from datetime import datetime
from typing import TYPE_CHECKING

from sqlalchemy import Boolean, DateTime, ForeignKey, Integer, String, UniqueConstraint, func
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base

if TYPE_CHECKING:
    from app.models.movie_frame import MovieFrame


class MultiplayerRoom(Base):
    __tablename__ = "multiplayer_rooms"

    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    code: Mapped[str] = mapped_column(String(6), unique=True, index=True)
    status: Mapped[str] = mapped_column(String(20), default="waiting", index=True)
    current_round_number: Mapped[int] = mapped_column(Integer, default=0)
    total_rounds: Mapped[int] = mapped_column(Integer)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now()
    )
    started_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    finished_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class RoomPlayer(Base):
    __tablename__ = "multiplayer_room_players"
    __table_args__ = (UniqueConstraint("room_id", "display_name"),)

    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    room_id: Mapped[str] = mapped_column(
        ForeignKey("multiplayer_rooms.id", ondelete="CASCADE"), index=True
    )
    player_token: Mapped[str] = mapped_column(String(36), unique=True, index=True)
    display_name: Mapped[str] = mapped_column(String(32))
    score: Mapped[int] = mapped_column(Integer, default=0)
    is_host: Mapped[bool] = mapped_column(Boolean, default=False)
    joined_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now()
    )


class RoomRound(Base):
    __tablename__ = "multiplayer_room_rounds"
    __table_args__ = (UniqueConstraint("room_id", "round_number"),)

    id: Mapped[int] = mapped_column(primary_key=True)
    room_id: Mapped[str] = mapped_column(
        ForeignKey("multiplayer_rooms.id", ondelete="CASCADE"), index=True
    )
    round_number: Mapped[int] = mapped_column(Integer)
    frame_id: Mapped[int] = mapped_column(
        ForeignKey("movie_frames.id", ondelete="CASCADE")
    )
    started_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    ended_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))

    frame: Mapped["MovieFrame"] = relationship()


class RoomGuess(Base):
    __tablename__ = "multiplayer_room_guesses"

    id: Mapped[int] = mapped_column(primary_key=True)
    round_id: Mapped[int] = mapped_column(
        ForeignKey("multiplayer_room_rounds.id", ondelete="CASCADE"), index=True
    )
    player_id: Mapped[str] = mapped_column(
        ForeignKey("multiplayer_room_players.id", ondelete="CASCADE"), index=True
    )
    answer_text: Mapped[str] = mapped_column(String(255))
    is_correct: Mapped[bool] = mapped_column(Boolean, default=False)
    points_awarded: Mapped[int] = mapped_column(Integer, default=0)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now()
    )

    player: Mapped[RoomPlayer] = relationship()
