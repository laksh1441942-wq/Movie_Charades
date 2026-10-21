"""KinoCheck API client.

Trailer / clip / featurette METADATA only. This module never downloads video.

Notes on integrating KinoCheck, verified against their docs:

- Auth header name depends on the account plan (`x-api-key`, `Api-Key`, or a
  `Bearer` token). We send all three: extra headers are harmless and it keeps
  the service working across plans.
- The documented movie lookup is `/movie/{tmdb_id}`. Check `https://api.kinocheck.de/`
  for the live shape; `_extract_videos` accepts `videos`, `results` or a nested
  `data.videos` so a response rename degrades gracefully rather than crashing.
- KinoCheck does NOT provide movie dialogue audio. Dialogue audio is a separate
  system, stored as `dialogues.audio_url`.

If the KinoCheck API changes, only this module needs updating.
"""

import logging
from typing import Any

import httpx

from app.config import settings

logger = logging.getLogger("movieguess.kinocheck")


class KinoCheckError(Exception):
    """Raised when KinoCheck cannot be reached or returns an error."""


def _auth_headers() -> dict[str, str]:
    """Headers covering the supported KinoCheck auth header names."""
    key = settings.kino_check_api_key
    return {
        "x-api-key": key,
        "Api-Key": key,
        "Authorization": f"Bearer {key}",
        "Content-Type": "application/json",
    }


def _request(path: str, params: dict[str, Any] | None = None) -> dict[str, Any]:
    """GET a KinoCheck endpoint with retries. Raises KinoCheckError on failure."""
    if not settings.kino_check_api_key:
        raise KinoCheckError("KINO_CHECK_API_KEY is not set. Add it to backend/.env")

    url = f"{settings.kino_check_base_url}{path}"
    last_error: Exception | None = None

    for attempt in range(settings.external_api_retries + 1):
        try:
            with httpx.Client(timeout=settings.external_api_timeout, follow_redirects=True) as client:
                response = client.get(url, params=params, headers=_auth_headers())

            if response.status_code in (401, 403):
                raise KinoCheckError(
                    "KinoCheck rejected the API key. Check KINO_CHECK_API_KEY."
                )
            if response.status_code == 404:
                raise KinoCheckError(f"KinoCheck has no data for {path}")
            response.raise_for_status()

            data = response.json()
            if not data:
                raise KinoCheckError(f"KinoCheck returned an empty result for {path}")
            return data

        except (httpx.TimeoutException, httpx.TransportError, httpx.HTTPStatusError) as exc:
            last_error = exc
            logger.warning("KinoCheck request failed (attempt %s): %s", attempt + 1, exc)
        except KinoCheckError:
            raise

    raise KinoCheckError(
        f"KinoCheck request to {path} failed after retries: {last_error}"
    )


def _extract_videos(data: dict[str, Any]) -> list[dict[str, Any]]:
    """Pull the video list out of whichever key KinoCheck returned."""
    for key in ("videos", "results", "data"):
        value = data.get(key)
        if isinstance(value, list):
            return value
        if isinstance(value, dict):
            for nested in ("videos", "results"):
                if isinstance(value.get(nested), list):
                    return value[nested]
    return []


def parse_video(video: dict[str, Any]) -> dict[str, Any]:
    """Normalise one KinoCheck video entry.

    Stores only identifiers and public URLs. No video files are fetched.
    """
    return {
        "provider_video_id": str(video.get("id") or video.get("video") or ""),
        "title": video.get("title"),
        "type": (video.get("type") or "unknown"),
        "quality": video.get("quality"),
        "runtime": video.get("runtime"),
        "language": video.get("language"),
        "published_at": video.get("published_at") or video.get("created"),
        "embed_url": video.get("embed") or video.get("embed_url"),
        "watch_url": video.get("watch") or video.get("url"),
    }


def get_movie_videos(tmdb_id: int) -> list[dict[str, Any]]:
    """All trailer/clip/featurette metadata for a TMDB movie id."""
    data = _request(f"/movie/{tmdb_id}")
    return [parse_video(video) for video in _extract_videos(data)]


def get_trailers(tmdb_id: int) -> list[dict[str, Any]]:
    """Only entries KinoCheck labels as trailers."""
    return [v for v in get_movie_videos(tmdb_id) if v["type"] == "trailer"]


def get_clips(tmdb_id: int) -> list[dict[str, Any]]:
    """Only entries KinoCheck labels as clips."""
    return [v for v in get_movie_videos(tmdb_id) if v["type"] == "clip"]


def get_featurettes(tmdb_id: int) -> list[dict[str, Any]]:
    """Only entries KinoCheck labels as featurettes."""
    return [v for v in get_movie_videos(tmdb_id) if v["type"] == "featurette"]


def find_by_tmdb_id(tmdb_id: int, video_type: str | None = None) -> list[dict[str, Any]]:
    """Videos for a movie, optionally narrowed to one type."""
    videos = get_movie_videos(tmdb_id)
    if video_type:
        videos = [v for v in videos if v["type"] == video_type]
    return videos