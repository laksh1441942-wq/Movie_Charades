"""Small shared helpers used by routes and services."""

import logging

from fastapi import status
from fastapi.responses import JSONResponse

logger = logging.getLogger("movieguess")


def fail(message: str, status_code: int = status.HTTP_400_BAD_REQUEST) -> JSONResponse:
    """Failed response envelope. Never leaks stack traces to the client."""
    logger.warning("API error (%s): %s", status_code, message)
    return JSONResponse(
        status_code=status_code,
        content={"success": False, "message": message},
    )


def clamp(value: float, low: float, high: float) -> float:
    """Restrict a number to a range. Used to sanity-check client timings."""
    return max(low, min(high, value))