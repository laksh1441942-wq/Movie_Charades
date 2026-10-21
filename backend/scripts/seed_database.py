"""Seed the database with 10 movies, 20 dialogues and 30 questions.

Audio is placeholder: short generated sine tones, one per dialogue, so the game
is fully playable without any copyrighted material or external API keys.

Run from the backend directory:
    python scripts/seed_database.py
"""

import math
import random
import struct
import sys
import wave
from pathlib import Path

# Allow `python scripts/seed_database.py` from the backend folder.
sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from sqlalchemy.orm import Session  # noqa: E402

from app.database import Base, SessionLocal, engine  # noqa: E402
from app.models import Dialogue, Movie, Question  # noqa: E402

AUDIO_DIR = Path(__file__).resolve().parent.parent / "app" / "static" / "audio"

# (title, original_title, year, language, genre, rating, tmdb_id)
MOVIES = [
    ("3 Idiots", "3 Idiots", "2009", "hi", "Comedy, Drama", 8.4, 37624),
    ("Dangal", "Dangal", "2016", "hi", "Drama, Sport", 8.3, 346698),
    ("PK", "PK", "2014", "hi", "Comedy, Drama", 8.4, 199174),
    ("The Dark Knight", "The Dark Knight", "2008", "en", "Action, Drama", 9.0, 155),
    ("Inception", "Inception", "2010", "en", "Sci-Fi, Thriller", 8.4, 27205),
    ("Interstellar", "Interstellar", "2014", "en", "Sci-Fi, Drama", 8.4, 157336),
    ("Forrest Gump", "Forrest Gump", "1994", "en", "Drama, Romance", 8.5, 13),
    ("The Godfather", "The Godfather", "1972", "en", "Crime, Drama", 8.7, 238),
    ("La La Land", "La La Land", "2016", "en", "Music, Romance", 8.0, 313369),
    ("Baahubali 2", "Baahubali 2: The Conclusion", "2017", "te", "Action, Drama", 8.2, 299534),
]

# (movie index, dialogue text, actor, difficulty, category)
DIALOGUES = [
    (0, "Bachpan ka dost sabse important hota hai.", "R. Kumar", "easy", "bollywood"),
    (0, "Peechhe mudke dekho, sab kuch badal jayega.", "R. Kumar", "medium", "bollywood"),
    (1, "Mere baal ko chhod do, pehle khana khilao.", "Aamir Khan", "easy", "bollywood"),
    (1, "Champions hum wohi hote hain jo haar ke baad bhi khelta hai.", "Aamir Khan", "medium", "bollywood"),
    (2, "Axe kabhi chilla kar nahi aati.", "Aamir Khan", "easy", "bollywood"),
    (2, "Chaar parivaar hain, chaar dharma.", "Anushka Sharma", "medium", "bollywood"),
    (3, "Why so serious?", "Heath Ledger", "easy", "hollywood"),
    (3, "Some men just want to watch the world burn.", "Alfred Pennyworth", "hard", "hollywood"),
    (4, "Your mind is the scene of the crime.", "Dom Cobb", "medium", "hollywood"),
    (4, "An idea is just a thought until it changes everything.", "Eames", "hard", "hollywood"),
    (5, "Murphy's law is not a law, it's a warning.", "Cooper", "medium", "hollywood"),
    (5, "We used to look up at the sky and wonder at our place in the stars.", "Cooper", "hard", "hollywood"),
    (6, "Mama always said life was like a box of chocolates.", "Forrest Gump", "easy", "hollywood"),
    (6, "Stupid is as stupid does.", "Forrest Gump", "medium", "hollywood"),
    (7, "I'm going to make him an offer he can't refuse.", "Vito Corleone", "easy", "hollywood"),
    (7, "Keep your friends close, enemies closer.", "Michael Corleone", "hard", "hollywood"),
    (8, "Here's to the fools who dream.", "Mia", "medium", "hollywood"),
    (8, "A bit of madness is key to give us new colours to see.", "Sebastian", "easy", "hollywood"),
    (9, "Jai Mahabali!", "Shivudu", "easy", "indian"),
    (9, "Sundarakanda, the young prince of Mahishmati.", "Shivudu", "medium", "indian"),
]

# (dialogue index, difficulty, correct movie index, distractor movie indexes)
QUESTION_PLAN = [
    (0, "easy", 0, [1, 2, 4]),
    (1, "medium", 0, [3, 6, 8]),
    (2, "easy", 1, [0, 2, 3]),
    (3, "medium", 1, [4, 5, 7]),
    (4, "easy", 2, [0, 1, 6]),
    (5, "medium", 2, [3, 5, 9]),
    (6, "easy", 3, [4, 7, 5]),
    (7, "hard", 3, [6, 8, 9]),
    (8, "medium", 4, [3, 5, 7]),
    (9, "hard", 4, [6, 8, 9]),
    (10, "medium", 5, [4, 3, 6]),
    (11, "hard", 5, [7, 8, 9]),
    (12, "easy", 6, [7, 3, 4]),
    (13, "medium", 6, [5, 8, 2]),
    (14, "easy", 7, [3, 6, 4]),
    (15, "hard", 7, [5, 6, 8]),
    (16, "medium", 8, [3, 5, 7]),
    (17, "easy", 8, [6, 4, 9]),
    (18, "easy", 9, [0, 1, 2]),
    (19, "medium", 9, [1, 6, 7]),
    # Extra questions so every dialogue can be asked more than once.
    (2, "easy", 1, [2, 4, 5]),
    (4, "medium", 2, [1, 3, 8]),
    (6, "easy", 3, [4, 6, 5]),
    (8, "medium", 4, [3, 5, 7]),
    (12, "easy", 6, [3, 4, 7]),
    (14, "easy", 7, [3, 6, 8]),
    (16, "medium", 8, [4, 5, 7]),
    (18, "easy", 9, [0, 1, 2]),
    (0, "medium", 0, [3, 5, 8]),
    (16, "medium", 8, [6, 7, 9]),
]


def generate_tone(path: Path, index: int) -> None:
    """Write a 1.5s placeholder WAV tone. No copyrighted audio involved."""
    sample_rate = 22050
    duration = 1.5
    frames = int(sample_rate * duration)
    # Different pitch per dialogue so clips are distinguishable.
    base_freq = 220 + (index * 55) % 660

    with wave.open(str(path), "w") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(sample_rate)
        samples = bytearray()
        for n in range(frames):
            # Fade in/out so it does not click.
            envelope = min(1.0, n / (sample_rate * 0.05), (frames - n) / (sample_rate * 0.05))
            freq = base_freq * (1 + 0.35 * (n / frames))  # slight glide
            value = int(12000 * envelope * math.sin(2 * math.pi * freq * n / sample_rate))
            samples += struct.pack("<h", value)
        wav.writeframes(bytes(samples))


def seed(db: Session) -> None:
    """Insert movies, dialogues and questions. Safe to run twice."""
    existing = db.query(Movie).count()
    if existing:
        print(f"Database already has {existing} movies. Use --reset to rebuild.")
        return

    AUDIO_DIR.mkdir(parents=True, exist_ok=True)

    movies: list[Movie] = []
    for title, original_title, release_date, language, genre, rating, tmdb_id in MOVIES:
        movie = Movie(
            tmdb_id=tmdb_id,
            title=title,
            original_title=original_title,
            release_date=release_date,
            language=language,
            genre=genre,
            rating=rating,
            overview=f"{title} ({release_date}) - placeholder overview loaded from seed data.",
            cast="",
            poster_url=None,
            backdrop_url=None,
        )
        movies.append(movie)
    db.add_all(movies)
    db.flush()

    dialogues: list[Dialogue] = []
    for i, (movie_idx, text, actor, difficulty, category) in enumerate(DIALOGUES):
        filename = f"placeholder_{i + 1:02d}.wav"
        audio_path = AUDIO_DIR / filename
        if not audio_path.exists():
            generate_tone(audio_path, i)

        dialogue = Dialogue(
            movie_id=movies[movie_idx].id,
            dialogue_text=text,
            actor=actor,
            audio_url=f"/static/audio/{filename}",
            difficulty=difficulty,
            category=category,
        )
        dialogues.append(dialogue)
    db.add_all(dialogues)
    db.flush()

    questions: list[Question] = []
    for dialogue_idx, difficulty, correct_idx, distractors in QUESTION_PLAN:
        correct_title = movies[correct_idx].title
        titles = [correct_title] + [movies[d].title for d in distractors]
        # Shuffle once at seed time so the stored row is not always correct_option=1.
        random.shuffle(titles)
        questions.append(
            Question(
                dialogue_id=dialogues[dialogue_idx].id,
                difficulty=difficulty,
                category=dialogues[dialogue_idx].category,
                option_1=titles[0],
                option_2=titles[1],
                option_3=titles[2],
                option_4=titles[3],
                correct_option=titles.index(correct_title) + 1,
            )
        )
    db.add_all(questions)

    db.commit()

    print(f"Seeded {len(movies)} movies, {len(dialogues)} dialogues, {len(questions)} questions.")
    print(f"Placeholder audio written to {AUDIO_DIR}")


def reset(db: Session) -> None:
    """Delete existing game + content rows."""
    from app.models import Game, GameAnswer

    db.query(GameAnswer).delete()
    db.query(Game).delete()
    db.query(Question).delete()
    db.query(Dialogue).delete()
    db.query(Movie).delete()
    db.commit()
    print("Cleared movies, dialogues, questions and games.")


def main() -> None:
    Base.metadata.create_all(bind=engine)
    db = SessionLocal()
    try:
        if "--reset" in sys.argv:
            reset(db)
        seed(db)
    finally:
        db.close()


if __name__ == "__main__":
    main()