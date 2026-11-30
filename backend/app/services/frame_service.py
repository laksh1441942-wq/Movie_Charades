"""Random licensed-frame selection and answer history for solo games."""

import random

from sqlalchemy import select
from sqlalchemy.orm import Session, selectinload

from app.models import FrameGameAnswer, MovieFrame
from app.schemas.question import QuestionOut


def already_served_frame_ids(db: Session, game_id: str) -> set[int]:
    rows = db.execute(
        select(FrameGameAnswer.frame_id).where(FrameGameAnswer.game_id == game_id)
    ).scalars()
    return set(rows)


def select_frame(
    db: Session,
    *,
    exclude_frame_ids: set[int] | None = None,
    difficulty: str | None = None,
) -> MovieFrame | None:
    query = select(MovieFrame).options(selectinload(MovieFrame.movie)).where(
        MovieFrame.is_active.is_(True)
    )
    if exclude_frame_ids:
        query = query.where(MovieFrame.id.notin_(exclude_frame_ids))
    if difficulty:
        query = query.where(MovieFrame.difficulty == difficulty)

    frames = db.execute(query).scalars().all()
    return random.choice(frames) if frames else None


def build_title_hint(title: str) -> str:
    """Mask every non-space character while retaining the title's word breaks."""
    return "   ".join(" ".join("_" for _ in word) for word in title.split())


def build_frame_question(
    frame: MovieFrame,
    *,
    question_number: int,
    total_questions: int,
    include_title_hint: bool = False,
) -> QuestionOut:
    return QuestionOut(
        frame_id=frame.id,
        image_url=f"/static/{frame.image_path}",
        title_hint=build_title_hint(frame.movie.title) if include_title_hint else None,
        license_name=frame.license_name,
        attribution=frame.attribution,
        source_url=frame.source_url,
        difficulty=frame.difficulty,
        category=frame.category,
        question_number=question_number,
        total_questions=total_questions,
        time_limit=0,
    )
