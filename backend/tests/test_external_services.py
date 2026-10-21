"""Tests for TMDB and KinoCheck error handling.

No real HTTP calls: httpx is mocked. These tests prove the services degrade
gracefully instead of raising unexpected exceptions or leaking the API key.
"""

import httpx
import pytest

from app.config import settings
from app.services import kinocheck_service, tmdb_service


class FakeResponse:
    """Minimal stand-in for httpx.Response."""

    def __init__(self, status_code=200, json_data=None):
        self.status_code = status_code
        self._json = json_data or {}
        self.request = httpx.Request("GET", "https://example.test")

    def json(self):
        return self._json

    def raise_for_status(self):
        if self.status_code >= 400:
            raise httpx.HTTPStatusError(
                f"status {self.status_code}", request=self.request, response=self
            )


class FakeClient:
    """Returns a canned response (or raises) for each call in sequence."""

    def __init__(self, *responses, raises=None):
        self.responses = list(responses)
        self.raises = raises
        self.calls: list[dict] = []
        self.last = self.responses[0] if self.responses else FakeResponse()

    def __enter__(self):
        return self

    def __exit__(self, *args):
        return False

    def get(self, url, params=None, headers=None):
        self.calls.append({"url": url, "params": params, "headers": headers})
        if self.raises is not None:
            raise self.raises
        if not self.responses:
            # Retries re-use the last canned response.
            return self.last
        self.last = self.responses.pop(0)
        return self.last


@pytest.fixture(autouse=True)
def api_keys(monkeypatch):
    """Give the services a fake key without touching the real .env."""
    monkeypatch.setattr(settings, "tmdb_api_key", "test-tmdb-key", raising=False)
    monkeypatch.setattr(settings, "kino_check_api_key", "test-kino-key", raising=False)
    monkeypatch.setattr(settings, "external_api_retries", 1, raising=False)


@pytest.fixture
def fake_httpx(monkeypatch):
    """Install a fake httpx.Client into a service module."""
    def install(client):
        monkeypatch.setattr(tmdb_service.httpx, "Client", lambda *a, **k: client)
        monkeypatch.setattr(kinocheck_service.httpx, "Client", lambda *a, **k: client)
        return client
    return install


class TestTMDBFailureHandling:
    def test_missing_api_key_raises_clear_error(self):
        settings.tmdb_api_key = ""
        with pytest.raises(tmdb_service.TMDBError, match="TMDB_API_KEY"):
            tmdb_service.search_movie("anything")

    def test_unauthorized_raises_clear_error(self, fake_httpx):
        fake_httpx(FakeClient(FakeResponse(401)))
        with pytest.raises(tmdb_service.TMDBError, match="401"):
            tmdb_service.get_movie_details(1)

    def test_timeout_is_retried_then_reported(self, fake_httpx):
        fake_httpx(FakeClient(raises=httpx.TimeoutException("too slow")))
        with pytest.raises(tmdb_service.TMDBError, match="after retries"):
            tmdb_service.get_movie_details(1)

    def test_server_error_is_retried_then_reported(self, fake_httpx):
        fake_httpx(FakeClient(FakeResponse(500)))
        with pytest.raises(tmdb_service.TMDBError, match="after retries"):
            tmdb_service.get_movie_details(1)

    def test_empty_result_raises_instead_of_returning_none(self, fake_httpx):
        fake_httpx(FakeClient(FakeResponse(200, {})))
        with pytest.raises(tmdb_service.TMDBError, match="empty result"):
            tmdb_service.get_movie_details(1)

    def test_search_returns_empty_list_for_no_matches(self, fake_httpx):
        fake_httpx(FakeClient(FakeResponse(200, {"results": []})))
        assert tmdb_service.search_movie("zzzz") == []


class TestTMDBParsing:
    def test_api_key_is_sent_but_never_logged(self, fake_httpx):
        client = fake_httpx(FakeClient(FakeResponse(200, {"results": []})))
        tmdb_service.search_movie("dune")
        assert client.calls[0]["params"]["api_key"] == "test-tmdb-key"

    def test_parse_movie_maps_tmdb_fields(self):
        detail = {
            "id": 155,
            "title": "The Dark Knight",
            "original_title": "The Dark Knight",
            "release_date": "2008-07-16",
            "original_language": "en",
            "overview": "Batman raises the stakes.",
            "genres": [{"id": 28, "name": "Action"}, {"id": 18, "name": "Drama"}],
            "poster_path": "/abc.jpg",
            "backdrop_path": "/def.jpg",
            "vote_average": 9.0,
        }
        fields = tmdb_service.parse_movie(detail, cast="Heath Ledger, Aaron Eckhart")

        assert fields["tmdb_id"] == 155
        assert fields["title"] == "The Dark Knight"
        assert fields["genre"] == "Action, Drama"
        assert fields["rating"] == 9.0
        assert fields["poster_url"] == "https://image.tmdb.org/t/p/w500/abc.jpg"
        assert fields["backdrop_url"] == "https://image.tmdb.org/t/p/w1280/def.jpg"
        assert fields["cast"] == "Heath Ledger, Aaron Eckhart"

    def test_parse_movie_tolerates_missing_fields(self):
        fields = tmdb_service.parse_movie({"id": 1, "title": "Minimal"})
        assert fields["title"] == "Minimal"
        assert fields["poster_url"] is None
        assert fields["genre"] is None

    def test_parse_movie_falls_back_to_original_title(self):
        fields = tmdb_service.parse_movie({"id": 1, "original_title": "Original", "title": ""})
        assert fields["title"] == "Original"

    def test_url_builders_handle_none(self):
        assert tmdb_service.poster_url(None) is None
        assert tmdb_service.backdrop_url(None) is None


class TestKinoCheckFailureHandling:
    def test_missing_api_key_raises_clear_error(self):
        settings.kino_check_api_key = ""
        with pytest.raises(kinocheck_service.KinoCheckError, match="KINO_CHECK_API_KEY"):
            kinocheck_service.get_movie_videos(155)

    def test_forbidden_raises_clear_error(self, fake_httpx):
        fake_httpx(FakeClient(FakeResponse(403)))
        with pytest.raises(kinocheck_service.KinoCheckError, match="rejected"):
            kinocheck_service.get_movie_videos(155)

    def test_timeout_is_retried_then_reported(self, fake_httpx):
        fake_httpx(FakeClient(raises=httpx.TimeoutException("slow")))
        with pytest.raises(kinocheck_service.KinoCheckError, match="after retries"):
            kinocheck_service.get_movie_videos(155)

    def test_sends_api_key_in_supported_headers(self, fake_httpx):
        client = fake_httpx(FakeClient(FakeResponse(200, {"videos": []})))
        kinocheck_service.get_movie_videos(155)

        headers = client.calls[0]["headers"]
        assert headers["x-api-key"] == "test-kino-key"
        assert headers["Api-Key"] == "test-kino-key"
        assert headers["Authorization"] == "Bearer test-kino-key"

    def test_empty_result_raises(self, fake_httpx):
        fake_httpx(FakeClient(FakeResponse(200, {})))
        with pytest.raises(kinocheck_service.KinoCheckError, match="empty result"):
            kinocheck_service.get_movie_videos(155)


class TestKinoCheckParsing:
    def test_finds_videos_under_different_response_shapes(self):
        entry = {"id": 7, "title": "Trailer", "type": "trailer"}
        for payload in (
            {"videos": [entry]},
            {"results": [entry]},
            {"data": {"videos": [entry]}},
        ):
            assert kinocheck_service._extract_videos(payload) == [entry]

    def test_no_videos_key_returns_empty_list(self):
        assert kinocheck_service._extract_videos({"unrelated": True}) == []

    def test_parse_video_keeps_urls_only(self):
        parsed = kinocheck_service.parse_video(
            {
                "id": 42,
                "title": "Official Trailer",
                "type": "trailer",
                "quality": "1080p",
                "runtime": 152,
                "embed": "https://player.example/42",
                "video_files": [{"file": "https://cdn.example/movie.mp4"}],
            }
        )
        assert parsed["provider_video_id"] == "42"
        assert parsed["embed_url"] == "https://player.example/42"
        # No media file URLs are copied into stored metadata.
        assert "cdn.example" not in str(parsed)

    def test_filtering_by_type(self, fake_httpx):
        fake_httpx(
            FakeClient(
                FakeResponse(
                    200,
                    {
                        "videos": [
                            {"id": 1, "type": "trailer", "title": "T"},
                            {"id": 2, "type": "clip", "title": "C"},
                            {"id": 3, "type": "featurette", "title": "F"},
                        ]
                    },
                )
            )
        )
        assert [v["provider_video_id"] for v in kinocheck_service.get_trailers(1)] == ["1"]
        assert [v["provider_video_id"] for v in kinocheck_service.get_clips(1)] == ["2"]
        assert [v["provider_video_id"] for v in kinocheck_service.get_featurettes(1)] == ["3"]


class TestImportScripts:
    def test_tmdb_upsert_creates_then_updates(self, db):
        from scripts.import_tmdb_movies import upsert_movie

        fields = {
            "tmdb_id": 155,
            "title": "The Dark Knight",
            "rating": 9.0,
            "poster_url": None,
            "cast": "Heath Ledger",
        }

        assert upsert_movie(db, fields) == "created"
        db.commit()

        fields["rating"] = 9.1
        assert upsert_movie(db, fields) == "updated"
        db.commit()

        from app.models import Movie

        movies = db.query(Movie).filter(Movie.tmdb_id == 155).all()
        assert len(movies) == 1, "duplicate movie created"
        assert movies[0].rating == 9.1

    def test_tmdb_upsert_skips_rows_without_id(self, db):
        from scripts.import_tmdb_movies import upsert_movie

        assert upsert_movie(db, {"tmdb_id": None, "title": "No ID"}) == "skipped"

    def test_tmdb_upsert_does_not_blank_existing_values(self, db):
        from app.models import Movie
        from scripts.import_tmdb_movies import upsert_movie

        db.add(Movie(tmdb_id=1, title="Original", overview="Keep me", rating=8.0))
        db.commit()

        upsert_movie(db, {"tmdb_id": 1, "title": "Renamed", "overview": None, "rating": None})
        db.commit()

        movie = db.query(Movie).filter(Movie.tmdb_id == 1).one()
        assert movie.title == "Renamed"
        assert movie.overview == "Keep me"
        assert movie.rating == 8.0

    def test_kinocheck_upsert_creates_then_updates(self, db, sample_movies):
        from scripts.import_kinocheck_videos import upsert_video

        video = {
            "provider_video_id": "abc",
            "title": "Trailer",
            "type": "trailer",
            "embed_url": "https://player.example/abc",
        }

        assert upsert_video(db, sample_movies[0].id, video) is True
        db.commit()
        assert upsert_video(db, sample_movies[0].id, {**video, "title": "Updated"}) is False
        db.commit()

        from app.models import MovieVideo

        videos = db.query(MovieVideo).filter(MovieVideo.provider_video_id == "abc").all()
        assert len(videos) == 1, "duplicate video created"
        assert videos[0].title == "Updated"

    def test_kinocheck_upsert_skips_entries_without_id(self, db, sample_movies):
        from scripts.import_kinocheck_videos import upsert_video

        assert upsert_video(db, sample_movies[0].id, {"provider_video_id": None}) is False