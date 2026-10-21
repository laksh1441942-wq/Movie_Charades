"""Application configuration.

Every secret lives here and is read from a .env file (or real env vars).
Nothing in this module is ever sent to the Flutter client.
"""

from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    # --- App ---
    app_name: str = "MovieGuess API"
    app_version: str = "0.1.0"
    debug: bool = True

    # --- Database ---
    # Normalised to the psycopg3 driver because SQLAlchemy 2 + psycopg3 is
    # what we install. Users may still write "postgresql://" in their .env.
    database_url: str = "postgresql+psycopg://postgres:postgres@localhost:5432/movieguess"

    # --- Game rules ---
    questions_per_game: int = 10
    default_time_limit: int = 10

    # --- External APIs ---
    tmdb_api_key: str = ""
    tmdb_base_url: str = "https://api.themoviedb.org/3"

    kino_check_api_key: str = ""
    kino_check_base_url: str = "https://api.kinocheck.de"

    # How long we wait on TMDB / KinoCheck before giving up (seconds).
    external_api_timeout: float = 10.0
    external_api_retries: int = 2

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    @property
    def sqlalchemy_url(self) -> str:
        """Return a DATABASE_URL that SQLAlchemy understands."""
        if self.database_url.startswith("postgresql://"):
            return self.database_url.replace("postgresql://", "postgresql+psycopg://", 1)
        if self.database_url.startswith("postgres://"):
            return self.database_url.replace("postgres://", "postgresql+psycopg://", 1)
        return self.database_url


@lru_cache
def get_settings() -> Settings:
    """Cached so the .env file is parsed once per process."""
    return Settings()


settings = get_settings()