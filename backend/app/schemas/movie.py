"""Pydantic schemas for what the client actually receives."""

from pydantic import BaseModel, ConfigDict, Field, Field


class MovieOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    title: str
    original_title: str | None = None
    release_date: str | None = None
    year: str | None = None
    language: str | None = None
    overview: str | None = None
    genre: str | None = None
    poster_url: str | None = None
    backdrop_url: str | None = None
    cast: str | None = None
    rating: float | None = None
    tmdb_id: int | None = None


class MovieSearchOut(BaseModel):
    query: str
    results: list[MovieOut]


class MovieVideoOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    provider_video_id: str = Field(..., description="KinoCheck video id.")
    title: str | None = None
    type: str = Field(..., description="trailer | clip | featurette")
    quality: str | None = None
    runtime: int | None = Field(None, description="Runtime in seconds, if reported.")
    language: str | None = None
    embed_url: str | None = Field(None, description="Public embed URL. No files are served here.")
    watch_url: str | None = None


class MovieVideosOut(BaseModel):
    movie_id: int
    title: str
    videos: list[MovieVideoOut] = Field(default_factory=list)