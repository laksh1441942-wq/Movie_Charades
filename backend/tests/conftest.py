"""Shared pytest fixtures.

Tests run against a real PostgreSQL test database so behaviour matches local
development exactly. The test database is created if it does not exist and all
tables are dropped/recreated per test.
"""

import os
import sys
from pathlib import Path

import pytest
from sqlalchemy import create_engine, text
from sqlalchemy.orm import Session, sessionmaker

BACKEND_ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(BACKEND_ROOT))
# Import scripts are loaded by name in the tests, not as a package.
sys.path.insert(0, str(BACKEND_ROOT / "scripts"))

from app.database import Base  # noqa: E402
from app.models import Dialogue, Game, Movie, Question  # noqa: E402

TEST_DATABASE_URL = os.getenv(
    "TEST_DATABASE_URL",
    "postgresql+psycopg://movieguess:movieguess@localhost:5432/movieguess_test",
)


@pytest.fixture(scope="session")
def engine():
    """Create the test database if needed, then build all tables."""
    # Connect to the default `postgres` DB to issue CREATE DATABASE.
    admin_url = TEST_DATABASE_URL.rsplit("/", 1)[0] + "/postgres"
    admin_engine = create_engine(admin_url, isolation_level="AUTOCOMMIT")
    db_name = TEST_DATABASE_URL.rsplit("/", 1)[1]

    with admin_engine.connect() as conn:
        exists = conn.execute(
            text("SELECT 1 FROM pg_database WHERE datname = :name"), {"name": db_name}
        ).scalar()
        if not exists:
            conn.execute(text(f'CREATE DATABASE "{db_name}"'))

    test_engine = create_engine(TEST_DATABASE_URL)
    Base.metadata.drop_all(test_engine)
    Base.metadata.create_all(test_engine)
    yield test_engine
    test_engine.dispose()


@pytest.fixture
def db(engine) -> Session:
    """Fresh, empty tables for each test."""
    Base.metadata.drop_all(engine)
    Base.metadata.create_all(engine)
    Session = sessionmaker(bind=engine, expire_on_commit=False)
    session = Session()
    yield session
    session.close()


@pytest.fixture
def sample_movies(db: Session) -> list[Movie]:
    movies = [
        Movie(title="3 Idiots", tmdb_id=1, release_date="2009-12-25"),
        Movie(title="Dangal", tmdb_id=2, release_date="2016-12-23"),
        Movie(title="PK", tmdb_id=3, release_date="2014-12-25"),
        Movie(title="Inception", tmdb_id=4, release_date="2010-07-16"),
    ]
    db.add_all(movies)
    db.commit()
    return movies


@pytest.fixture
def sample_questions(db: Session, sample_movies: list[Movie]) -> list[Question]:
    """Two dialogues, five questions, mixed difficulty."""
    dialogues = []
    for i, movie in enumerate(sample_movies[:2]):
        dialogue = Dialogue(
            movie_id=movie.id,
            dialogue_text=f"Dialogue line {i + 1}",
            actor="Test Actor",
            audio_url=f"/static/audio/test_{i + 1}.wav",
            difficulty="easy" if i == 0 else "medium",
            category="test",
        )
        dialogues.append(dialogue)
    db.add_all(dialogues)
    db.commit()

    titles = [m.title for m in sample_movies]
    questions = [
        Question(
            dialogue_id=dialogues[0].id,
            difficulty="easy",
            category="test",
            option_1=titles[0],
            option_2=titles[1],
            option_3=titles[2],
            option_4=titles[3],
            correct_option=1,
        ),
        Question(
            dialogue_id=dialogues[0].id,
            difficulty="easy",
            category="test",
            option_1=titles[1],
            option_2=titles[0],
            option_3=titles[2],
            option_4=titles[3],
            correct_option=2,
        ),
        Question(
            dialogue_id=dialogues[1].id,
            difficulty="medium",
            category="test",
            option_1=titles[2],
            option_2=titles[3],
            option_3=titles[0],
            option_4=titles[1],
            correct_option=3,
        ),
        Question(
            dialogue_id=dialogues[1].id,
            difficulty="hard",
            category="test",
            option_1=titles[3],
            option_2=titles[2],
            option_3=titles[1],
            option_4=titles[0],
            correct_option=4,
        ),
        Question(
            dialogue_id=dialogues[1].id,
            difficulty="expert",
            category="test",
            option_1=titles[0],
            option_2=titles[3],
            option_3=titles[2],
            option_4=titles[1],
            correct_option=1,
        ),
        # Three easy questions in total, so the streak test can ask for
        # difficulty="easy" three times without exhausting the pool.
        Question(
            dialogue_id=dialogues[1].id,
            difficulty="easy",
            category="test",
            option_1=titles[1],
            option_2=titles[2],
            option_3=titles[3],
            option_4=titles[0],
            correct_option=4,
        ),
    ]
    db.add_all(questions)
    db.commit()
    return questions


@pytest.fixture
def finished_game(db: Session) -> Game:
    game = Game(id="test-game-id", total_questions=3, status="finished", score=1200)
    db.add(game)
    db.commit()
    return game