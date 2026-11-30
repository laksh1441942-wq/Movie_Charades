"""HTTP-level multiplayer room, scoring, and answer-hiding tests."""

from datetime import datetime, timedelta, timezone

import pytest
from fastapi.testclient import TestClient

from app.database import Base, get_db
from app.main import app
from app.models import MultiplayerRoom, RoomRound
from app.services import frame_service


@pytest.fixture
def client(db):
    Base.metadata.create_all(bind=db.get_bind())

    def override_get_db():
        yield db

    app.dependency_overrides[get_db] = override_get_db
    with TestClient(app) as test_client:
        yield test_client
    app.dependency_overrides.clear()


def create_player(client, name):
    response = client.post("/api/multiplayer/rooms", json={"player_name": name})
    assert response.status_code == 200
    return response.json()


def test_correct_guesses_score_by_order_and_hide_answer_in_chat(
    client, sample_frames
):
    host = create_player(client, "Host")
    second = client.post(
        f"/api/multiplayer/rooms/{host['room_code']}/join",
        json={"player_name": "Second"},
    ).json()
    third = client.post(
        f"/api/multiplayer/rooms/{host['room_code']}/join",
        json={"player_name": "Third"},
    ).json()

    start = client.post(
        f"/api/multiplayer/rooms/{host['room_code']}/start",
        json={"player_token": host["player_token"]},
    )
    assert start.status_code == 204
    state_url = f"/api/multiplayer/rooms/{host['room_code']}"
    headers = {"X-Player-Token": host["player_token"]}
    active = client.get(state_url, headers=headers).json()
    frame_id = active["question"]["frame_id"]
    title = next(frame.movie.title for frame in sample_frames if frame.id == frame_id)
    assert active["question"]["title_hint"] == frame_service.build_title_hint(title)

    for wrong_guess in ("Not this movie", "Definitely not this one"):
        response = client.post(
            f"{state_url}/guesses",
            headers={"X-Player-Token": third["player_token"]},
            json={"guess": wrong_guess},
        )
        assert response.status_code == 200

    for player in (host, second):
        response = client.post(
            f"{state_url}/guesses",
            headers={"X-Player-Token": player["player_token"]},
            json={"guess": title},
        )
        assert response.status_code == 200
        assert response.json()["correct"] is True

    active = client.get(state_url, headers=headers).json()
    assert active["phase"] == "playing"
    assert active["correct_title"] is None

    response = client.post(
        f"{state_url}/guesses",
        headers={"X-Player-Token": third["player_token"]},
        json={"guess": title},
    )
    assert response.status_code == 200
    assert response.json()["correct"] is True

    active = client.get(state_url, headers=headers).json()
    assert active["phase"] == "scoreboard"
    assert active["correct_title"] == title
    assert title not in str(active["chat"])
    assert [message["text"] for message in active["chat"]] == [
        "Not this movie",
        "Definitely not this one",
        "Guessed correctly!",
        "Guessed correctly!",
        "Guessed correctly!",
    ]
    assert [message["points_awarded"] for message in active["chat"]] == [
        0,
        0,
        300,
        200,
        100,
    ]

    repeated = client.post(
        f"{state_url}/guesses",
        headers={"X-Player-Token": host["player_token"]},
        json={"guess": title},
    )
    assert repeated.status_code == 409


def test_round_scoreboard_reveals_title_then_finishes_with_leaderboard(
    client, sample_frames, db
):
    host = create_player(client, "Host")
    guest = client.post(
        f"/api/multiplayer/rooms/{host['room_code']}/join",
        json={"player_name": "Guest"},
    ).json()
    client.post(
        f"/api/multiplayer/rooms/{host['room_code']}/start",
        json={"player_token": host["player_token"]},
    )
    room = db.query(MultiplayerRoom).filter_by(code=host["room_code"]).one()
    room.total_rounds = 1
    current_round = db.query(RoomRound).filter_by(room_id=room.id).one()
    title = next(
        frame.movie.title for frame in sample_frames if frame.id == current_round.frame_id
    )
    now = datetime.now(timezone.utc)
    current_round.started_at = now - timedelta(seconds=61)
    db.commit()

    state_url = f"/api/multiplayer/rooms/{host['room_code']}"
    response = client.get(
        state_url, headers={"X-Player-Token": guest["player_token"]}
    )
    assert response.status_code == 200
    scoreboard = response.json()
    assert scoreboard["phase"] == "scoreboard"
    assert scoreboard["correct_title"] == title
    assert len(scoreboard["round_scores"]) == 2
    assert title not in str(scoreboard["chat"])

    current_round.ended_at = now - timedelta(seconds=6)
    db.commit()
    finished = client.get(
        state_url, headers={"X-Player-Token": host["player_token"]}
    ).json()
    assert finished["phase"] == "finished"
    assert [player["player_name"] for player in finished["leaderboard"]] == [
        "Host",
        "Guest",
    ]


def test_room_requires_two_players_before_start(client, sample_frames):
    host = create_player(client, "Host")
    response = client.post(
        f"/api/multiplayer/rooms/{host['room_code']}/start",
        json={"player_token": host["player_token"]},
    )
    assert response.status_code == 409
    assert "two players" in response.json()["message"]
