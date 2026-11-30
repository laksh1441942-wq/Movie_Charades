"""Server-authoritative room lifecycle, timed rounds, and guess scoring."""

import secrets
import string
import uuid
from datetime import datetime, timedelta, timezone

from fastapi import HTTPException, status
from sqlalchemy import func, select
from sqlalchemy.orm import Session, joinedload

from app.config import settings
from app.models import (
    MultiplayerRoom,
    MovieFrame,
    RoomGuess,
    RoomPlayer,
    RoomRound,
)
from app.schemas.multiplayer import (
    RoomChatMessageOut,
    RoomCredentialsOut,
    RoomGuessOut,
    RoomPlayerOut,
    RoomStateOut,
)
from app.services import frame_service

ROUND_SECONDS = 60
SCOREBOARD_SECONDS = 5
ROOM_CODE_ALPHABET = string.ascii_uppercase + string.digits


def _http_error(code: int, message: str) -> HTTPException:
    return HTTPException(status_code=code, detail=message)


def _normalized_name(name: str) -> str:
    return " ".join(name.strip().split())


def _room_by_code(db: Session, code: str, *, lock: bool = False) -> MultiplayerRoom:
    query = select(MultiplayerRoom).where(MultiplayerRoom.code == code.strip().upper())
    if lock:
        query = query.with_for_update()
    room = db.execute(query).scalar_one_or_none()
    if room is None:
        raise _http_error(status.HTTP_404_NOT_FOUND, "Room code not found.")
    return room


def _player_for_token(db: Session, room_id: str, token: str) -> RoomPlayer:
    player = db.execute(
        select(RoomPlayer).where(
            RoomPlayer.room_id == room_id,
            RoomPlayer.player_token == token,
        )
    ).scalar_one_or_none()
    if player is None:
        raise _http_error(status.HTTP_403_FORBIDDEN, "Player token is invalid for this room.")
    return player


def _new_credentials(room: MultiplayerRoom, player: RoomPlayer) -> RoomCredentialsOut:
    return RoomCredentialsOut(
        room_code=room.code,
        player_token=player.player_token,
        player_name=player.display_name,
        is_host=player.is_host,
    )


def create_room(db: Session, player_name: str) -> RoomCredentialsOut:
    name = _normalized_name(player_name)
    if not name:
        raise _http_error(status.HTTP_422_UNPROCESSABLE_ENTITY, "Enter a player name.")

    frame_count = db.execute(
        select(func.count(MovieFrame.id)).where(MovieFrame.is_active.is_(True))
    ).scalar() or 0
    if frame_count == 0:
        raise _http_error(
            status.HTTP_409_CONFLICT,
            "No movie frames are available. Import frames before creating a room.",
        )

    for _ in range(10):
        code = "".join(secrets.choice(ROOM_CODE_ALPHABET) for _ in range(6))
        if db.execute(
            select(MultiplayerRoom.id).where(MultiplayerRoom.code == code)
        ).scalar_one_or_none() is None:
            break
    else:
        raise _http_error(status.HTTP_503_SERVICE_UNAVAILABLE, "Could not create a room code.")

    room = MultiplayerRoom(
        id=str(uuid.uuid4()),
        code=code,
        status="waiting",
        total_rounds=min(settings.questions_per_game, frame_count),
    )
    player = RoomPlayer(
        id=str(uuid.uuid4()),
        room_id=room.id,
        player_token=str(uuid.uuid4()),
        display_name=name,
        is_host=True,
    )
    db.add_all([room, player])
    db.commit()
    return _new_credentials(room, player)


def join_room(db: Session, code: str, player_name: str) -> RoomCredentialsOut:
    room = _room_by_code(db, code, lock=True)
    if room.status != "waiting":
        raise _http_error(status.HTTP_409_CONFLICT, "This room has already started.")

    name = _normalized_name(player_name)
    if not name:
        raise _http_error(status.HTTP_422_UNPROCESSABLE_ENTITY, "Enter a player name.")
    existing_names = db.execute(
        select(RoomPlayer.display_name).where(RoomPlayer.room_id == room.id)
    ).scalars()
    if name.casefold() in {entry.casefold() for entry in existing_names}:
        raise _http_error(status.HTTP_409_CONFLICT, "That player name is already in this room.")

    player = RoomPlayer(
        id=str(uuid.uuid4()),
        room_id=room.id,
        player_token=str(uuid.uuid4()),
        display_name=name,
    )
    db.add(player)
    db.commit()
    return _new_credentials(room, player)


def _new_round(db: Session, room: MultiplayerRoom, now: datetime) -> None:
    used_frame_ids = set(
        db.execute(
            select(RoomRound.frame_id).where(RoomRound.room_id == room.id)
        ).scalars()
    )
    frame = frame_service.select_frame(db, exclude_frame_ids=used_frame_ids)
    if frame is None:
        room.status = "finished"
        room.finished_at = now
        return

    round_number = room.current_round_number + 1
    db.add(
        RoomRound(
            room_id=room.id,
            round_number=round_number,
            frame_id=frame.id,
            started_at=now,
        )
    )
    room.current_round_number = round_number
    room.status = "playing"
    if room.started_at is None:
        room.started_at = now


def start_room(db: Session, code: str, player_token: str) -> None:
    room = _room_by_code(db, code, lock=True)
    player = _player_for_token(db, room.id, player_token)
    if not player.is_host:
        raise _http_error(status.HTTP_403_FORBIDDEN, "Only the host can start the game.")
    if room.status != "waiting":
        raise _http_error(status.HTTP_409_CONFLICT, "This room is not waiting to start.")

    player_count = db.execute(
        select(func.count(RoomPlayer.id)).where(RoomPlayer.room_id == room.id)
    ).scalar() or 0
    if player_count < 2:
        raise _http_error(status.HTTP_409_CONFLICT, "At least two players are required.")

    _new_round(db, room, datetime.now(timezone.utc))
    db.commit()


def _current_round(db: Session, room: MultiplayerRoom) -> RoomRound | None:
    if room.current_round_number == 0:
        return None
    return db.execute(
        select(RoomRound)
        .options(joinedload(RoomRound.frame).joinedload(MovieFrame.movie))
        .where(
            RoomRound.room_id == room.id,
            RoomRound.round_number == room.current_round_number,
        )
    ).scalar_one_or_none()


def _advance_room(db: Session, room: MultiplayerRoom, now: datetime) -> bool:
    if room.status != "playing":
        return False

    current_round = _current_round(db, room)
    if current_round is None:
        raise _http_error(status.HTTP_500_INTERNAL_SERVER_ERROR, "Room round is missing.")

    changed = False
    deadline = current_round.started_at + timedelta(seconds=ROUND_SECONDS)
    if current_round.ended_at is None and now >= deadline:
        current_round.ended_at = deadline
        changed = True

    if current_round.ended_at is not None:
        next_round_at = current_round.ended_at + timedelta(seconds=SCOREBOARD_SECONDS)
        if now >= next_round_at:
            if room.current_round_number >= room.total_rounds:
                room.status = "finished"
                room.finished_at = next_round_at
            else:
                _new_round(db, room, now)
            changed = True

    if changed:
        db.commit()
    return changed


def _player_outputs(
    players: list[RoomPlayer], round_points: dict[str, int] | None = None
) -> list[RoomPlayerOut]:
    points = round_points or {}
    return [
        RoomPlayerOut(
            player_name=player.display_name,
            score=player.score,
            is_host=player.is_host,
            points_this_round=points.get(player.id, 0),
        )
        for player in players
    ]


def room_state(
    db: Session,
    code: str,
    player_token: str,
    *,
    now: datetime | None = None,
) -> RoomStateOut:
    room = _room_by_code(db, code, lock=True)
    _player_for_token(db, room.id, player_token)
    current_time = now or datetime.now(timezone.utc)
    _advance_room(db, room, current_time)

    players = list(
        db.execute(
            select(RoomPlayer)
            .where(RoomPlayer.room_id == room.id)
            .order_by(RoomPlayer.joined_at, RoomPlayer.id)
        ).scalars()
    )
    current_round = _current_round(db, room)
    chat: list[RoomChatMessageOut] = []
    round_points: dict[str, int] = {}
    if current_round is not None:
        guesses = list(
            db.execute(
                select(RoomGuess)
                .options(joinedload(RoomGuess.player))
                .where(RoomGuess.round_id == current_round.id)
                .order_by(RoomGuess.id)
            ).scalars()
        )
        for guess in guesses:
            chat.append(
                RoomChatMessageOut(
                    player_name=guess.player.display_name,
                    text="Guessed correctly!" if guess.is_correct else guess.answer_text,
                    is_correct=guess.is_correct,
                    points_awarded=guess.points_awarded,
                    created_at=guess.created_at,
                )
            )
            if guess.is_correct:
                round_points[guess.player_id] = guess.points_awarded

    if room.status == "waiting":
        phase = "waiting"
    elif room.status == "finished":
        phase = "finished"
    elif current_round is not None and current_round.ended_at is not None:
        phase = "scoreboard"
    else:
        phase = "playing"

    question = None
    correct_title = None
    time_remaining = 0
    if current_round is not None:
        question = frame_service.build_frame_question(
            current_round.frame,
            question_number=current_round.round_number,
            total_questions=room.total_rounds,
            include_title_hint=True,
        )
        if phase == "playing":
            deadline = current_round.started_at + timedelta(seconds=ROUND_SECONDS)
            time_remaining = max(0, int((deadline - current_time).total_seconds() + 0.999))
        elif current_round.ended_at is not None:
            correct_title = current_round.frame.movie.title

    leaderboard = sorted(players, key=lambda player: (-player.score, player.joined_at))
    round_scores = sorted(
        players,
        key=lambda player: (-round_points.get(player.id, 0), -player.score, player.joined_at),
    )
    return RoomStateOut(
        room_code=room.code,
        status=room.status,
        phase=phase,
        players=_player_outputs(players),
        leaderboard=_player_outputs(leaderboard),
        round_number=room.current_round_number,
        total_rounds=room.total_rounds,
        question=question,
        time_remaining=time_remaining,
        chat=chat,
        correct_title=correct_title,
        round_scores=_player_outputs(round_scores, round_points),
    )


def submit_guess(
    db: Session,
    code: str,
    player_token: str,
    guess_text: str,
    *,
    now: datetime | None = None,
) -> RoomGuessOut:
    room = _room_by_code(db, code, lock=True)
    player = _player_for_token(db, room.id, player_token)
    current_time = now or datetime.now(timezone.utc)
    _advance_room(db, room, current_time)

    current_round = _current_round(db, room)
    if room.status != "playing" or current_round is None or current_round.ended_at is not None:
        db.commit()
        raise _http_error(status.HTTP_409_CONFLICT, "This picture is no longer accepting guesses.")

    if db.execute(
        select(RoomGuess.id).where(
            RoomGuess.round_id == current_round.id,
            RoomGuess.player_id == player.id,
            RoomGuess.is_correct.is_(True),
        ).limit(1)
    ).scalar_one_or_none() is not None:
        raise _http_error(status.HTTP_409_CONFLICT, "You already guessed correctly this round.")

    text = " ".join(guess_text.casefold().strip().split())
    title = " ".join(current_round.frame.movie.title.casefold().split())
    correct = bool(text) and text == title
    points = 0
    if correct:
        prior_correct = db.execute(
            select(func.count(RoomGuess.id)).where(
                RoomGuess.round_id == current_round.id,
                RoomGuess.is_correct.is_(True),
            )
        ).scalar() or 0
        player_count = db.execute(
            select(func.count(RoomPlayer.id)).where(RoomPlayer.room_id == room.id)
        ).scalar() or 0
        points = max(100, (player_count - prior_correct) * 100)
        player.score += points

    db.add(
        RoomGuess(
            round_id=current_round.id,
            player_id=player.id,
            answer_text=guess_text.strip(),
            is_correct=correct,
            points_awarded=points,
        )
    )
    db.flush()
    if correct:
        correct_player_count = db.execute(
            select(func.count(RoomGuess.id)).where(
                RoomGuess.round_id == current_round.id,
                RoomGuess.is_correct.is_(True),
            )
        ).scalar() or 0
        player_count = db.execute(
            select(func.count(RoomPlayer.id)).where(RoomPlayer.room_id == room.id)
        ).scalar() or 0
        if correct_player_count == player_count:
            current_round.ended_at = current_time

    db.commit()
    return RoomGuessOut(
        correct=correct,
        points_awarded=points,
        message="Correct! Your answer is hidden from chat." if correct else "Guess shared with the room.",
    )
