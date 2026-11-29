"""MovieGuess API entry point.

Kept intentionally small: it creates the FastAPI app, registers routers,
installs the error handlers and (in debug only) creates tables on startup.
"""

import logging
from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import FastAPI, HTTPException, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from fastapi.staticfiles import StaticFiles
from sqlalchemy.exc import SQLAlchemyError

from app.config import settings
from app.database import Base, engine
from app.routes import game, health, multiplayer

STATIC_DIR = Path(__file__).parent / "static"
WEB_DIR = Path(__file__).parent / "web"

# SQL statement echo is controlled by DEBUG in config.py; INFO for everything else.
logging.basicConfig(level=logging.INFO, format="%(levelname)s %(name)s: %(message)s")
logging.getLogger("sqlalchemy.engine.Engine").setLevel(logging.WARNING)
logger = logging.getLogger("movieguess")


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Startup / shutdown hooks."""
    if settings.debug:
        # Convenience for local dev. In production you would run migrations.
        Base.metadata.create_all(bind=engine)
        logger.info("Tables ensured on startup (debug mode)")
    yield


app = FastAPI(
    title=settings.app_name,
    version=settings.app_version,
    description=(
        "Random movie-frame guessing game API.\n\n"
        "Flow: `POST /api/game/start` -> `GET /api/game/question` -> "
        "`POST /api/game/answer` (x N) -> `POST /api/game/finish`.\n\n"
        "The correct answer is never included in the question payload; it is "
        "returned only after the player submits an answer."
    ),
    lifespan=lifespan,
)

# Flutter web / mobile clients and local tooling.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.exception_handler(HTTPException)
async def http_exception_handler(request: Request, exc: HTTPException) -> JSONResponse:
    """Return the standard {success: false, message: ...} envelope."""
    return JSONResponse(
        status_code=exc.status_code,
        content={"success": False, "message": exc.detail},
    )


@app.exception_handler(RequestValidationError)
async def validation_exception_handler(request: Request, exc: RequestValidationError) -> JSONResponse:
    """Keep client errors in the same envelope as everything else."""
    return JSONResponse(
        status_code=422,
        content={"success": False, "message": "Invalid request payload", "details": exc.errors()},
    )


@app.exception_handler(SQLAlchemyError)
async def database_exception_handler(request: Request, exc: SQLAlchemyError) -> JSONResponse:
    """Never leak SQL or stack traces to the client."""
    logger.exception("Database error on %s", request.url.path)
    return JSONResponse(
        status_code=503,
        content={"success": False, "message": "Database error. Please try again."},
    )


@app.exception_handler(Exception)
async def unhandled_exception_handler(request: Request, exc: Exception) -> JSONResponse:
    logger.exception("Unhandled error on %s", request.url.path)
    return JSONResponse(
        status_code=500,
        content={"success": False, "message": "Internal server error"},
    )


# Serves pre-extracted, authorized frame images from app/static.
app.mount("/static", StaticFiles(directory=STATIC_DIR), name="static")

app.include_router(health.router)
app.include_router(game.router)
app.include_router(multiplayer.router)

if WEB_DIR.is_dir():
    app.mount("/", StaticFiles(directory=WEB_DIR, html=True), name="web")
else:

    @app.get("/", include_in_schema=False)
    def root() -> dict:
        """Friendly pointer to the API docs when no web bundle is installed."""
        return {"message": "MovieGuess API", "docs": "/docs"}