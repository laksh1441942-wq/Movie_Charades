"""Movie endpoints: read-only access to the local movie catalogue."""

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Movie, MovieVideo
from app.schemas.movie import MovieOut, MovieSearchOut, MovieVideoOut, MovieVideosOut
from app.services import kinocheck_service
from app.utils.helpers import fail

router = APIRouter(prefix="/api/movies", tags=["movies"])


@router.get(
    "",
    response_model=list[MovieOut],
    summary="List movies",
    description="Movies stored in the local database (seeded or imported from TMDB).",
)
def list_movies(
    limit: int = Query(50, ge=1, le=200),
    offset: int = Query(0, ge=0),
    db: Session = Depends(get_db),
) -> list[MovieOut]:
    rows = db.execute(
        select(Movie).order_by(Movie.title).limit(limit).offset(offset)
    ).scalars()
    return [MovieOut.model_validate(m) for m in rows]


@router.get(
    "/search",
    response_model=MovieSearchOut,
    summary="Search movies by title",
    description="Case-insensitive partial match on title or original title.",
)
def search_movies(
    q: str = Query(..., min_length=1, description="Text to search for"),
    limit: int = Query(20, ge=1, le=100),
    db: Session = Depends(get_db),
) -> MovieSearchOut:
    pattern = f"%{q.strip()}%"
    rows = db.execute(
        select(Movie)
        .where(or_(Movie.title.ilike(pattern), Movie.original_title.ilike(pattern)))
        .limit(limit)
    ).scalars()
    return MovieSearchOut(query=q, results=[MovieOut.model_validate(m) for m in rows])


@router.get(
    "/{movie_id}/videos",
    response_model=MovieVideosOut,
    summary="Stored video metadata for a movie",
    description=(
        "Trailer / clip / featurette metadata previously imported from KinoCheck. "
        "Returns stored URLs only: the API never downloads or proxies video files. "
        "Add `?fetch=true` to query KinoCheck live (requires KINO_CHECK_API_KEY)."
    ),
    responses={404: {"description": "Movie not found"}},
)
def get_movie_videos(
    movie_id: int,
    fetch: bool = Query(False, description="Query KinoCheck live instead of the database."),
    db: Session = Depends(get_db),
) -> MovieVideosOut:
    movie = db.get(Movie, movie_id)
    if movie is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail=f"Movie {movie_id} not found"
        )

    if fetch:
        if not movie.tmdb_id:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Movie {movie_id} has no tmdb_id, so KinoCheck cannot be queried",
            )
        try:
            videos = kinocheck_service.get_movie_videos(movie.tmdb_id)
        except kinocheck_service.KinoCheckError as exc:
            return fail(str(exc), status_code=status.HTTP_502_BAD_GATEWAY)

        return MovieVideosOut(
            movie_id=movie.id, title=movie.title, videos=[MovieVideoOut(**v) for v in videos]
        )

    rows = db.execute(select(MovieVideo).where(MovieVideo.movie_id == movie_id)).scalars()
    return MovieVideosOut(
        movie_id=movie.id,
        title=movie.title,
        videos=[MovieVideoOut.model_validate(v) for v in rows],
    )


@router.get(
    "/{movie_id}",
    response_model=MovieOut,
    summary="Get one movie",
    description="Full movie details for a single movie id.",
    responses={404: {"description": "Movie not found"}},
)
def get_movie(movie_id: int, db: Session = Depends(get_db)) -> MovieOut:
    movie = db.get(Movie, movie_id)
    if movie is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail=f"Movie {movie_id} not found"
        )
    return MovieOut.model_validate(movie)