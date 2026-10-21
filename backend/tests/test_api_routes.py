"""HTTP-level tests for the documented endpoints.

Uses FastAPI's TestClient so routing, validation and error envelopes are
covered without a running server. The app's global DB dependency is overridden
to point at the test database.
"""

import pytest
from fastapi.testclient import TestClient

from app.database import Base, get_db
from app.main import app


@pytest.fixture
def client(db):
    """TestClient wired to the test database."""
    Base.metadata.create_all(bind=db.get_bind())

    def override_get_db():
        yield db

    app.dependency_overrides[get_db] = override_get_db
    with TestClient(app) as test_client:
        yield test_client
    app.dependency_overrides.clear()


class TestHealthEndpoint:
    def test_health_reports_ok(self, client, sample_questions):
        response = client.get("/api/health")
        assert response.status_code == 200

        body = response.json()
        assert body["status"] == "ok"
        assert body["database"] == "connected"
        assert body["content"]["questions"] == 6

    def test_health_never_leaks_secrets(self, client):
        body = client.get("/api/health").text
        assert "api_key" not in body.lower()
        assert "password" not in body.lower()


class TestGameEndpoints:
    def test_start_returns_game_id(self, client, sample_questions):
        response = client.post("/api/game/start")
        assert response.status_code == 200

        body = response.json()
        assert body["total_questions"] == 10
        assert len(body["game_id"]) == 36

    def test_question_payload_shape(self, client, sample_questions):
        game_id = client.post("/api/game/start").json()["game_id"]
        body = client.get("/api/game/question", params={"game_id": game_id}).json()

        assert body["has_next"] is True
        question = body["question"]
        assert set(question.keys()) == {
            "question_id",
            "dialogue_id",
            "audio_url",
            "options",
            "difficulty",
            "category",
            "question_number",
            "total_questions",
            "time_limit",
        }
        assert len(question["options"]) == 4
        assert question["question_number"] == 1

    def test_answer_and_finish_round_trip(self, client, sample_questions):
        game_id = client.post("/api/game/start").json()["game_id"]
        question = client.get("/api/game/question", params={"game_id": game_id}).json()["question"]

        answer = client.post(
            "/api/game/answer",
            params={"game_id": game_id},
            json={"question_id": question["question_id"], "selected_option": 1, "response_time": 2.5},
        )
        assert answer.status_code == 200
        assert set(answer.json().keys()) == {
            "correct", "correct_option", "correct_text", "points", "score", "streak", "explanation"
        }

        result = client.post("/api/game/finish", json={"game_id": game_id}).json()
        assert result["total"] == 10
        assert result["correct"] + result["wrong"] == 1

    def test_out_of_range_option_is_rejected(self, client, sample_questions):
        game_id = client.post("/api/game/start").json()["game_id"]
        question = client.get("/api/game/question", params={"game_id": game_id}).json()["question"]

        response = client.post(
            "/api/game/answer",
            params={"game_id": game_id},
            json={"question_id": question["question_id"], "selected_option": 9, "response_time": 2.0},
        )
        assert response.status_code == 422
        assert response.json()["success"] is False

    def test_unknown_game_returns_the_error_envelope(self, client):
        response = client.get("/api/game/question", params={"game_id": "missing"})
        assert response.status_code == 404
        assert response.json() == {
            "success": False,
            "message": "Game 'missing' not found",
        }

    def test_missing_game_id_is_a_validation_error(self, client):
        response = client.get("/api/game/question")
        assert response.status_code == 422
        body = response.json()
        assert body["success"] is False
        assert "details" in body

    def test_difficulty_filter(self, client, sample_questions):
        game_id = client.post("/api/game/start").json()["game_id"]
        question = client.get(
            "/api/game/question", params={"game_id": game_id, "difficulty": "expert"}
        ).json()["question"]
        assert question["difficulty"] == "expert"

    def test_stats_endpoint(self, client, sample_questions):
        body = client.get("/api/game/stats").json()
        assert body == {"best_score": 0, "games_played": 0}


class TestMovieEndpoints:
    def test_list_movies(self, client, sample_movies):
        response = client.get("/api/movies")
        assert response.status_code == 200
        assert [m["title"] for m in response.json()] == [
            "3 Idiots", "Dangal", "Inception", "PK"
        ]

    def test_movie_includes_year(self, client, sample_movies):
        movie = client.get("/api/movies", params={"limit": 1}).json()[0]
        assert movie["year"] == "2009"

    def test_get_single_movie(self, client, sample_movies):
        movie_id = sample_movies[0].id
        assert client.get(f"/api/movies/{movie_id}").json()["title"] == "3 Idiots"

    def test_missing_movie_returns_404_envelope(self, client):
        response = client.get("/api/movies/999999")
        assert response.status_code == 404
        assert response.json()["success"] is False

    def test_search_is_case_insensitive(self, client, sample_movies):
        body = client.get("/api/movies/search", params={"q": "INCE"}).json()
        assert body["query"] == "INCE"
        assert [m["title"] for m in body["results"]] == ["Inception"]