"""Frame manifest import validation and provenance persistence."""

import csv
from pathlib import Path

import pytest
from sqlalchemy.orm import sessionmaker

from app.models import Movie, MovieFrame
from scripts import import_frames


def write_manifest(path: Path, image_path: str) -> None:
    with path.open("w", newline="", encoding="utf-8") as file:
        writer = csv.DictWriter(
            file,
            fieldnames=[
                "movie_title",
                "image_path",
                "license",
                "source_url",
                "attribution",
                "source_timestamp_ms",
            ],
        )
        writer.writeheader()
        writer.writerow(
            {
                "movie_title": "A Licensed Film",
                "image_path": image_path,
                "license": "CC BY 4.0",
                "source_url": "https://example.test/film",
                "attribution": "Film creator",
                "source_timestamp_ms": "12000",
            }
        )


def configure_import(monkeypatch, db, static_dir: Path) -> None:
    monkeypatch.setattr(import_frames, "engine", db.get_bind())
    monkeypatch.setattr(
        import_frames,
        "SessionLocal",
        sessionmaker(bind=db.get_bind(), expire_on_commit=False),
    )
    monkeypatch.setattr(import_frames, "STATIC_DIR", static_dir)


def test_imports_frame_and_license_metadata(tmp_path, db, monkeypatch):
    static_dir = tmp_path / "static"
    frame_file = static_dir / "frames" / "frame.jpg"
    frame_file.parent.mkdir(parents=True)
    frame_file.write_bytes(b"test frame")
    manifest = tmp_path / "frames.csv"
    write_manifest(manifest, "frames/frame.jpg")
    configure_import(monkeypatch, db, static_dir)

    assert import_frames.import_manifest(manifest) == 1
    frame = db.query(MovieFrame).one()
    assert frame.image_path == "frames/frame.jpg"
    assert frame.license_name == "CC BY 4.0"
    assert frame.attribution == "Film creator"
    assert frame.source_timestamp_ms == 12000


def test_deactivates_frames_missing_from_manifest(tmp_path, db, monkeypatch):
    static_dir = tmp_path / "static"
    frame_file = static_dir / "frames" / "new-frame.jpg"
    frame_file.parent.mkdir(parents=True)
    frame_file.write_bytes(b"new frame")
    manifest = tmp_path / "frames.csv"
    write_manifest(manifest, "frames/new-frame.jpg")

    old_movie = Movie(title="Removed Demo")
    db.add(old_movie)
    db.flush()
    old_frame = MovieFrame(
        movie_id=old_movie.id,
        image_path="frames/removed-frame.jpg",
        license_name="Original procedural demo illustration",
    )
    db.add(old_frame)
    db.commit()
    configure_import(monkeypatch, db, static_dir)

    assert import_frames.import_manifest(manifest) == 1
    db.refresh(old_frame)
    assert old_frame.is_active is False


def test_rejects_paths_outside_static_dir(tmp_path, db, monkeypatch):
    static_dir = tmp_path / "static"
    static_dir.mkdir()
    manifest = tmp_path / "frames.csv"
    write_manifest(manifest, "../outside.jpg")
    configure_import(monkeypatch, db, static_dir)

    with pytest.raises(ValueError, match="inside app/static"):
        import_frames.import_manifest(manifest)


def test_missing_manifest_has_actionable_error(tmp_path):
    with pytest.raises(FileNotFoundError, match="scripts/extract_frames.py"):
        import_frames.import_manifest(tmp_path / "frames.csv")


def test_imports_bundled_demo_frames(db, monkeypatch):
    backend_dir = Path(__file__).resolve().parents[1]
    static_dir = backend_dir / "app" / "static"
    manifest = backend_dir / "data" / "frames.csv"
    configure_import(monkeypatch, db, static_dir)

    assert import_frames.import_manifest(manifest) == 16
    assert db.query(MovieFrame).count() == 16
