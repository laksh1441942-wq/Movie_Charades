"""Extract random stills from a locally stored video you are authorized to use.

Requires ffmpeg and ffprobe on PATH. The source video is never copied into the
repository; only the extracted frames and a CSV manifest are written.
"""

import argparse
import csv
import json
import random
import shutil
import subprocess
import uuid
from pathlib import Path

BACKEND_DIR = Path(__file__).resolve().parent.parent
FRAME_DIR = BACKEND_DIR / "app" / "static" / "frames"
MANIFEST = BACKEND_DIR / "data" / "frames.csv"


def duration_seconds(video: Path) -> float:
    result = subprocess.run(
        [
            "ffprobe",
            "-v",
            "error",
            "-show_entries",
            "format=duration",
            "-of",
            "json",
            str(video),
        ],
        check=True,
        capture_output=True,
        text=True,
    )
    return float(json.loads(result.stdout)["format"]["duration"])


def extract(
    video: Path,
    title: str,
    count: int,
    license_name: str,
    source_url: str | None,
    attribution: str | None,
) -> int:
    if not shutil.which("ffmpeg") or not shutil.which("ffprobe"):
        raise RuntimeError("ffmpeg and ffprobe must both be installed and available on PATH.")
    if not video.is_file():
        raise FileNotFoundError(f"Video file does not exist: {video}")
    if count < 1:
        raise ValueError("count must be at least one.")
    if not title.strip():
        raise ValueError("Provide the movie title.")
    if not license_name.strip():
        raise ValueError("Provide the media license; do not extract footage without authorization.")

    duration = duration_seconds(video)
    last_whole_second = int(duration) - 1
    if last_whole_second < 2 or count > last_whole_second - 1:
        raise ValueError("Video is too short for the requested number of distinct frame timestamps.")

    FRAME_DIR.mkdir(parents=True, exist_ok=True)
    timestamps = sorted(random.sample(range(1, last_whole_second), count))
    rows = []
    for timestamp in timestamps:
        filename = f"{uuid.uuid4().hex}.jpg"
        output = FRAME_DIR / filename
        subprocess.run(
            [
                "ffmpeg",
                "-v",
                "error",
                "-ss",
                str(timestamp),
                "-i",
                str(video),
                "-frames:v",
                "1",
                "-q:v",
                "3",
                str(output),
            ],
            check=True,
        )
        rows.append(
            {
                "movie_title": title.strip(),
                "image_path": f"frames/{filename}",
                "license": license_name.strip(),
                "source_url": source_url or "",
                "attribution": attribution or "",
                "source_timestamp_ms": timestamp * 1000,
                "difficulty": "medium",
                "category": "",
            }
        )

    MANIFEST.parent.mkdir(parents=True, exist_ok=True)
    fields = [
        "movie_title",
        "image_path",
        "license",
        "source_url",
        "attribution",
        "source_timestamp_ms",
        "difficulty",
        "category",
    ]
    exists = MANIFEST.exists()
    with MANIFEST.open("a", newline="", encoding="utf-8") as file:
        writer = csv.DictWriter(file, fieldnames=fields)
        if not exists:
            writer.writeheader()
        writer.writerows(rows)
    return len(rows)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--video", required=True, type=Path, help="Local authorized video file.")
    parser.add_argument("--title", required=True, help="Movie title to associate with extracted frames.")
    parser.add_argument("--count", type=int, default=10, help="Number of randomly timed stills.")
    parser.add_argument("--license", required=True, dest="license_name", help="License or rights basis.")
    parser.add_argument("--source-url", help="Source page or license details URL.")
    parser.add_argument("--attribution", help="Credit text required by the media license.")
    args = parser.parse_args()
    count = extract(
        args.video,
        args.title,
        args.count,
        args.license_name,
        args.source_url,
        args.attribution,
    )
    print(f"Extracted {count} frame(s) and updated {MANIFEST}.")


if __name__ == "__main__":
    main()
