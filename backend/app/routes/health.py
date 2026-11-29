"""Health endpoint used to confirm the API and DB are up."""

from fastapi import APIRouter, Depends
from sqlalchemy import func, select, text
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Movie, MovieFrame

router = APIRouter(prefix="/api", tags=["health"])


@router.get(
    "/health",
    summary="Health check",
    description="Reports API status, database connectivity and how much content is loaded.",
)
def health(db: Session = Depends(get_db)) -> dict:
    database_ok = True
    counts = {"movies": 0, "frames": 0}

    try:
        db.execute(text("SELECT 1"))
        counts = {
            "movies": db.execute(select(func.count(Movie.id))).scalar() or 0,
            "frames": db.execute(select(func.count(MovieFrame.id))).scalar() or 0,
        }
    except Exception:  # noqa: BLE001 - health check must never raise
        database_ok = False

    return {
        "status": "ok" if database_ok else "degraded",
        "database": "connected" if database_ok else "unavailable",
        "content": counts,
    }