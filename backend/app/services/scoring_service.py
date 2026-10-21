"""Scoring rules.

This is the ONLY place where points are calculated. If scoring changes later,
change this file and nothing else.
"""

from enum import Enum


class Difficulty(str, Enum):
    EASY = "easy"
    MEDIUM = "medium"
    HARD = "hard"
    EXPERT = "expert"


# Difficulty multipliers (section 6 of the spec).
DIFFICULTY_MULTIPLIER: dict[str, float] = {
    Difficulty.EASY.value: 1.0,
    Difficulty.MEDIUM.value: 1.5,
    Difficulty.HARD.value: 2.0,
    Difficulty.EXPERT.value: 3.0,
}

# Streak bonuses (section 6 of the spec).
STREAK_BONUS: list[tuple[int, float]] = [
    (10, 0.50),
    (5, 0.25),
    (3, 0.10),
]

BASE_SCORE = 100
POINTS_PER_REMAINING_SECOND = 10


def difficulty_multiplier(difficulty: str) -> float:
    """Unknown difficulties fall back to medium (1.5x)."""
    return DIFFICULTY_MULTIPLIER.get((difficulty or "").lower(), DIFFICULTY_MULTIPLIER["medium"])


def streak_multiplier(streak: int) -> float:
    """Return 1.0 / 1.10 / 1.25 / 1.50 based on the current streak."""
    for threshold, bonus in STREAK_BONUS:
        if streak >= threshold:
            return 1 + bonus
    return 1.0


def calculate_points(
    *,
    difficulty: str,
    time_limit: int,
    response_time: float,
    streak: int,
    correct: bool,
) -> int:
    """Points for a single answer.

    correct      -> 0 points.
    base         -> 100
    time bonus   -> remaining_seconds * 10
    difficulty   -> base * multiplier
    streak       -> difficulty * streak multiplier

    `streak` is the streak AFTER this answer, so the first answer of a streak
    of 3 is the one that unlocks the +10%.
    """
    if not correct:
        return 0

    remaining_seconds = max(0.0, time_limit - max(0.0, response_time))
    base = BASE_SCORE + remaining_seconds * POINTS_PER_REMAINING_SECOND
    with_difficulty = base * difficulty_multiplier(difficulty)
    return int(round(with_difficulty * streak_multiplier(streak)))