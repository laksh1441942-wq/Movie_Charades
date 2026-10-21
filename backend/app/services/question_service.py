"""Question selection and safe question payload building.

All question-picking rules live here so the route functions stay thin:
  - random selection
  - no duplicate questions inside the same game
  - optional difficulty filter
  - randomised option order
  - never leak the correct answer
"""

import random

from sqlalchemy import select
from sqlalchemy.orm import Session, selectinload

from app.config import settings
from app.models import Dialogue, GameAnswer, Question
from app.schemas.question import QuestionOut


def already_asked_question_ids(db: Session, game_id: str) -> set[int]:
    """Question ids already served in this game, read from its answer rows."""
    rows = db.execute(
        select(GameAnswer.question_id).where(GameAnswer.game_id == game_id)
    ).scalars()
    return set(rows)


def select_question(
    db: Session,
    *,
    exclude_question_ids: set[int] | None = None,
    difficulty: str | None = None,
) -> Question | None:
    """Pick one random question, optionally filtered and excluding duplicates.

    Returns None when the pool is exhausted or empty.
    """
    exclude = exclude_question_ids or set()

    query = select(Question).options(
        selectinload(Question.dialogue).selectinload(Dialogue.movie)
    )

    if difficulty:
        query = query.where(Question.difficulty == difficulty)
    if exclude:
        query = query.where(Question.id.notin_(exclude))

    questions = db.execute(query).scalars().all()
    if not questions:
        return None

    return random.choice(questions)


def shuffled_options(question: Question) -> list[int]:
    """Return stored option indexes (0-3) in a random display order.

    We shuffle INDEXES, not titles, so the mapping back to `correct_option`
    survives. The caller stores this order on the served question, which is how
    the client's `selected_option` (1-4, display order) is translated back into
    a stored option on submit.
    """
    indexes = list(range(len(question.options)))
    random.shuffle(indexes)
    return indexes


def build_question_out(
    question: Question,
    *,
    question_number: int,
    total_questions: int,
    option_order: list[int],
) -> QuestionOut:
    """Build the client payload with options in `option_order` and no answer key."""
    options = question.options
    return QuestionOut(
        question_id=question.id,
        dialogue_id=question.dialogue_id,
        audio_url=question.dialogue.audio_url,
        options=[options[i] for i in option_order],
        difficulty=question.difficulty,
        category=question.category,
        question_number=question_number,
        total_questions=total_questions,
        time_limit=settings.default_time_limit,
    )