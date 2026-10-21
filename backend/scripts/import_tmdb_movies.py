"""Import movie metadata from TMDB into PostgreSQL.

Duplicates are avoided by tmdb_id: a movie that is already stored is updated
instead of inserted again.

Usage:
    python scripts/import_tmdb_movies.py --popular 25
    python scripts/import_tmdb_movies.py --search "3 Idiots"
    python scripts/import_tmdb_movies.py --year 1994 --limit 20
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
from app.models import Movie  # noqa: E402
from app.services import tmdb_service  # noqa: E402

# TMDB allows roughly 50 requests per 10 seconds. 0.25s between calls keeps us
# comfortably inside that without needing a rate limiter.
REQUEST_DELAY_SECONDS = 0.25


def upsert_movie(db: Session, fields: dict) -> str:
    """Insert or update one movie by tmdb_id. Returns 'created' or 'updated'."""
    tmdb_id = fields["tmdb_id"]
    if not tmdb_id:
        return "skipped"

    existing = db.execute(select(Movie).where(Movie.tmdb_id == tmdb_id)).scalar_one_or_none()

    if existing is None:
        db.add(Movie(**fields))
        return "created"

    for key, value in fields.items():
        # Only overwrite with real data; do not blank out existing values with None.
        if value is not None:
            setattr(existing, key, value)
    return "updated"


def import_movies(db: Session, tmdb_ids: list[int], with_cast: bool = True) -> dict[str, int]:
    """Fetch details for each tmdb_id and store them."""
    counts = {"created": 0, "updated": 0, "skipped": 0, "failed": 0}

    for i, tmdb_id in enumerate(tmdb_ids, start=1):
        try:
            detail = tmdb_service.get_movie_details(tmdb_id)
            cast = tmdb_service.get_credits(tmdb_id) if with_cast else None
            fields = tmdb_service.parse_movie(detail, cast=cast)
            outcome = upsert_movie(db, fields)
            counts[outcome] += 1
            print(f"  [{i}/{len(tmdb_ids)}] {outcome:8s} {fields['title']} ({fields['release_date']})")

        except tmdb_service.TMDBError as exc:
            # One bad movie must not stop the whole import.
            counts["failed"] += 1
            print(f"  [{i}/{len(tmdb_ids)}] failed    tmdb_id={tmdb_id}: {exc}", file=sys.stderr)

        db.commit()
        time.sleep(REQUEST_DELAY_SECONDS)

    return counts


def main() -> None:
    parser = argparse.ArgumentParser(description="Import movies from TMDB")
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument("--popular", type=int, metavar="PAGES", help="Import N pages of popular movies.")
    source.add_argument("--search", metavar="TITLE", help="Import movies matching a title.")
    source.add_argument("--year", type=int, metavar="YEAR", help="Discover movies from a release year.")
    parser.add_argument("--limit", type=int, default=30, help="Maximum movies to import.")
    parser.add_argument("--no-cast", action="store_true", help="Skip the credits call.")
    args = parser.parse_args()

    if not settings.tmdb_api_key:
        print("TMDB_API_KEY is not set. Add it to backend/.env first.", file=sys.stderr)
        sys.exit(1)

    Base.metadata.create_all(bind=engine)
    db = SessionLocal()

    try:
        if args.popular:
            print(f"Fetching {args.popular} page(s) of popular movies...")
            results: list[dict] = []
            for page in range(1, args.popular + 1):
                results.extend(tmdb_service.get_popular_movies(page=page))
        elif args.search:
            print(f"Searching TMDB for '{args.search}'...")
            results = tmdb_service.search_movie(args.search)
        else:
            print(f"Discovering movies from {args.year}...")
            results = tmdb_service.discover_movies(year=args.year)

        if not results:
            print("TMDB returned no results.", file=sys.stderr)
            sys.exit(1)

        tmdb_ids = [r["id"] for r in results if r.get("id")][: args.limit]
        print(f"Importing {len(tmdb_ids)} movies (credits={'off' if args.no_cast else 'on'})...\n")

        counts = import_movies(db, tmdb_ids, with_cast=not args.no_cast)
        print(f"\nDone: {counts}")
    finally:
        db.close()


if __name__ == "__main__":
    main()