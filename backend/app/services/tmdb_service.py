"""TMDB API client.

All TMDB knowledge lives in this file. If TMDB changes its API, only this
module needs updating.

The API key is read from settings and used only here. It is never logged and
never returned to the Flutter client.
"""

import logging
from typing import Any

import httpx

from app.config import settings

logger = logging.getLogger("movieguess.tmdb")

TMDB_IMAGE_BASE = "https://image.tmdb.org/t/p"


class TMDBError(Exception):
    """Raised when TMDB cannot be reached or returns an error."""


def _request(path: str, params: dict[str, Any] | None = None) -> dict[str, Any]:
    """GET a TMDB endpoint with retries. Raises TMDBError on failure."""
    if not settings.tmdb_api_key:
        raise TMDBError("TMDB_API_KEY is not set. Add it to backend/.env")

    url = f"{settings.tmdb_base_url}{path}"
    query = {"api_key": settings.tmdb_api_key, **(params or {})}

    last_error: Exception | None = None

    for attempt in range(settings.external_api_retries + 1):
        try:
            with httpx.Client(timeout=settings.external_api_timeout) as client:
                response = client.get(url, params=query)

            if response.status_code == 401:
                raise TMDBError("TMDB rejected the API key (401). Check TMDB_API_KEY.")
            if response.status_code == 404:
                raise TMDBError(f"TMDB has no data for {path}")
            if response.status_code == 429:
                # Rate limited: back off and try once more.
                logger.warning("TMDB rate limit hit, backing off")
                raise httpx.HTTPStatusError(
                    "rate limited", request=response.request, response=response
                )
            response.raise_for_status()

            data = response.json()
            if not data:
                raise TMDBError(f"TMDB returned an empty result for {path}")
            return data

        except (httpx.TimeoutException, httpx.TransportError, httpx.HTTPStatusError) as exc:
            last_error = exc
            logger.warning("TMDB request failed (attempt %s): %s", attempt + 1, exc)
        except TMDBError:
            raise

    raise TMDBError(f"TMDB request to {path} failed after retries: {last_error}")


def poster_url(path: str | None, size: str = "w500") -> str | None:
    """Build a full poster URL from TMDB's relative path."""
    return f"{TMDB_IMAGE_BASE}/{size}{path}" if path else None


def backdrop_url(path: str | None, size: str = "w1280") -> str | None:
    """Build a full backdrop URL from TMDB's relative path."""
    return f"{TMDB_IMAGE_BASE}/{size}{path}" if path else None


def search_movie(query: str, page: int = 1) -> list[dict[str, Any]]:
    """Search movies by title. Returns raw TMDB result dicts."""
    data = _request("/search/movie", {"query": query, "page": page})
    return data.get("results", [])


def get_movie_details(tmdb_id: int) -> dict[str, Any]:
    """Full detail for one movie, including genres and cast."""
    return _request(f"/movie/{tmdb_id}")


def get_credits(tmdb_id: int) -> list[str]:
    """Top billed cast names for a movie, comma separated."""
    data = _request(f"/movie/{tmdb_id}/credits")
    cast = data.get("cast", [])[:8]
    return ", ".join(person.get("name", "") for person in cast if person.get("name"))


def get_popular_movies(page: int = 1) -> list[dict[str, Any]]:
    """Currently popular movies."""
    data = _request("/movie/popular", {"page": page})
    return data.get("results", [])


def discover_movies(page: int = 1, year: int | None = None) -> list[dict[str, Any]]:
    """Discover movies, optionally from a given release year."""
    params: dict[str, Any] = {
        "page": page,
        "sort_by": "popularity.desc",
        "include_video": "false",
        "include_adult": "false",
    }
    if year:
        params["primary_release_year"] = year

    data = _request("/discover/movie", params)
    return data.get("results", [])


def parse_movie(detail: dict[str, Any], cast: str | None = None) -> dict[str, Any]:
    """Convert a TMDB detail payload into Movie model fields.

    Keeping this mapping in one place means a TMDB field rename only affects
    this function.
    """
    genres = detail.get("genres") or []
    genre = ", ".join(g["name"] for g in genres if g.get("name"))

    original = detail.get("original_title") or detail.get("title")

    return {
        "tmdb_id": detail.get("id"),
        "title": detail.get("title") or original or "Untitled",
        "original_title": original,
        "release_date": detail.get("release_date"),
        "language": detail.get("original_language"),
        "overview": detail.get("overview"),
        "genre": genre or None,
        "poster_url": poster_url(detail.get("poster_path")),
        "backdrop_url": backdrop_url(detail.get("backdrop_path")),
        "cast": cast,
        "rating": detail.get("vote_average"),
    }