"""Import trailer / clip / featurette METADATA from KinoCheck.

Flow: movies that already have a tmdb_id -> KinoCheck -> store video metadata.
No video files are downloaded. Re-running updates existing rows instead of
duplicating them.

Usage:
    python scripts/import_kinocheck_videos.py
    python scripts/import_kinocheck_videos.py --type trailer --limit 5
"""

import argparse
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from sqlalchemy import select  # noqa: E402
from sqlalchemy.orm import Session  # noqa: E402

from app.config import settings  # noqa: E402
from app.database import Base, SessionLocal, engine  # noqa: E402
from app.models import Movie, MovieVideo  # noqa: E402
from app.services import kinocheck_service  # noqa: E402

REQUEST_DELAY_SECONDS = 0.5


def upsert_video(db: Session, movie_id: int, video: dict) -> bool:
    """Insert or update one video row. Returns True when created."""
    provider_video_id = video.get("provider_video_id")
    if not provider_video_id:
        return False

    existing = db.execute(
        select(MovieVideo).where(
            MovieVideo.movie_id == movie_id,
            MovieVideo.provider_video_id == provider_video_id,
        )
    ).scalar_one_or_none()

    values = {
        "title": video.get("title"),
        "type": video.get("type") or "unknown",
        "quality": video.get("quality"),
        "runtime": video.get("runtime"),
        "language": video.get("language"),
        "published_at": str(video["published_at"]) if video.get("published_at") else None,
        "embed_url": video.get("embed_url"),
        "watch_url": video.get("watch_url"),
    }

    if existing is None:
        db.add(
            MovieVideo(
                movie_id=movie_id,
                provider="kinocheck",
                provider_video_id=provider_video_id,
                **values,
            )
        )
        return True

    for key, value in values.items():
        if value is not None:
            setattr(existing, key, value)
    return False


def import_videos(db: Session, movies: list[Movie], video_type: str | None) -> dict[str, int]:
    """Fetch and store video metadata for each movie."""
    counts = {"created": 0, "updated": 0, "no_videos": 0, "failed": 0, "skipped": 0}

    for i, movie in enumerate(movies, start=1):
        if not movie.tmdb_id:
            counts["skipped"] += 1
            print(f"  [{i}/{len(movies)}] skipped  {movie.title} (no tmdb_id)")
            continue

        try:
            videos = kinocheck_service.find_by_tmdb_id(movie.tmdb_id, video_type=video_type)
        except kinocheck_service.KinoCheckError as exc:
            # Keep going: one failing movie should not abort the import.
            counts["failed"] += 1
            print(f"  [{i}/{len(movies)}] failed   {movie.title}: {exc}", file=sys.stderr)
            continue

        created = sum(upsert_video(db, movie.id, video) for video in videos)
        if not videos:
            counts["no_videos"] += 1
            print(f"  [{i}/{len(movies)}] none     {movie.title}")
        else:
            counts["created"] += created
            counts["updated"] += len(videos) - created
            print(f"  [{i}/{len(movies)}] ok       {movie.title}: {len(videos)} videos")

        db.commit()
        time.sleep(REQUEST_DELAY_SECONDS)

    return counts


def main() -> None:
    parser = argparse.ArgumentParser(description="Import KinoCheck video metadata (no downloads)")
    parser.add_argument(
        "--type",
        dest="video_type",
        choices=["trailer", "clip", "featurette"],
        help="Only import one video type.",
    )
    parser.add_argument("--limit", type=int, default=10, help="Maximum movies to process.")
    args = parser.parse_args()

    if not settings.kino_check_api_key:
        print("KINO_CHECK_API_KEY is not set. Add it to backend/.env first.", file=sys.stderr)
        sys.exit(1)

    Base.metadata.create_all(bind=engine)
    db = SessionLocal()

    try:
        movies = db.execute(
            select(Movie).where(Movie.tmdb_id.is_not(None)).order_by(Movie.id).limit(args.limit)
        ).scalars().all()

        if not movies:
            print(
                "No movies with a tmdb_id found. Run scripts/import_tmdb_movies.py first.",
                file=sys.stderr,
            )
            sys.exit(1)

        print(
            f"Importing KinoCheck metadata for {len(movies)} movie(s), "
            f"type={args.video_type or 'all'}. No video files will be downloaded.\n"
        )

        counts = import_videos(db, movies, args.video_type)
        print(f"\nDone: {counts}")
    finally:
        db.close()


if __name__ == "__main__":
    main()