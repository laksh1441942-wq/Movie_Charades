"""Import authorized stills from a CSV manifest into the frame library.

Run from the backend directory:
    python scripts/import_frames.py --manifest data/frames.csv
"""

import argparse
import csv
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from sqlalchemy import func, select  # noqa: E402

from app.database import Base, SessionLocal, engine  # noqa: E402
from app.models import Movie, MovieFrame  # noqa: E402

BACKEND_DIR = Path(__file__).resolve().parent.parent
STATIC_DIR = BACKEND_DIR / "app" / "static"
IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp"}


def import_manifest(manifest: Path) -> int:
    """Validate the manifest and synchronize active frames, retaining provenance."""
    if not manifest.is_file():
        raise FileNotFoundError(
            f"Frame manifest not found: {manifest}. Generate it first with "
            "scripts/extract_frames.py or provide an existing CSV with --manifest."
        )

    Base.metadata.create_all(bind=engine)
    db = SessionLocal()
    imported = 0
    manifest_paths: set[str] = set()
    try:
        with manifest.open(newline="", encoding="utf-8") as file:
            reader = csv.DictReader(file)
            required = {"movie_title", "image_path", "license"}
            if not reader.fieldnames or not required.issubset(reader.fieldnames):
                raise ValueError(
                    "Manifest must include movie_title, image_path, and license columns."
                )

            for line_number, row in enumerate(reader, start=2):
                title = (row.get("movie_title") or "").strip()
                relative_path = (row.get("image_path") or "").strip()
                license_name = (row.get("license") or "").strip()
                if not title or not relative_path or not license_name:
                    raise ValueError(
                        f"Line {line_number}: movie_title, image_path, and license are required."
                    )

                image_path = (STATIC_DIR / relative_path).resolve()
                try:
                    image_path.relative_to(STATIC_DIR.resolve())
                except ValueError as exc:
                    raise ValueError(
                        f"Line {line_number}: image_path must stay inside app/static."
                    ) from exc
                if image_path.suffix.lower() not in IMAGE_EXTENSIONS:
                    raise ValueError(
                        f"Line {line_number}: use a JPG, PNG, or WebP frame image."
                    )
                if not image_path.is_file():
                    raise ValueError(
                        f"Line {line_number}: frame file does not exist: {relative_path}"
                    )

                movie = db.execute(
                    select(Movie).where(func.lower(Movie.title) == title.casefold())
                ).scalar_one_or_none()
                if movie is None:
                    movie = Movie(title=title)
                    db.add(movie)
                    db.flush()

                stored_path = image_path.relative_to(STATIC_DIR.resolve()).as_posix()
                manifest_paths.add(stored_path)
                frame = db.execute(
                    select(MovieFrame).where(MovieFrame.image_path == stored_path)
                ).scalar_one_or_none()
                if frame is None:
                    frame = MovieFrame(image_path=stored_path, movie_id=movie.id, license_name=license_name)
                    db.add(frame)

                frame.movie_id = movie.id
                frame.license_name = license_name
                frame.source_url = (row.get("source_url") or "").strip() or None
                frame.attribution = (row.get("attribution") or "").strip() or None
                timestamp = (row.get("source_timestamp_ms") or "").strip()
                frame.source_timestamp_ms = int(timestamp) if timestamp else None
                frame.difficulty = (row.get("difficulty") or "medium").strip() or "medium"
                frame.category = (row.get("category") or "").strip() or None
                frame.is_active = True
                imported += 1

        if manifest_paths:
            frames = db.execute(select(MovieFrame).where(MovieFrame.is_active.is_(True))).scalars()
            for frame in frames:
                if frame.image_path not in manifest_paths:
                    frame.is_active = False

        db.commit()
        return imported
    except Exception:
        db.rollback()
        raise
    finally:
        db.close()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--manifest",
        type=Path,
        default=BACKEND_DIR / "data" / "frames.csv",
        help="CSV file with authorized frame paths and license details.",
    )
    args = parser.parse_args()
    try:
        count = import_manifest(args.manifest)
    except FileNotFoundError as exc:
        parser.error(str(exc))
    print(f"Imported {count} movie frame(s).")


if __name__ == "__main__":
    main()
