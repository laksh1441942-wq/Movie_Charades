"""Scoring rules from section 6 of the spec."""

from app.services.scoring_service import (
    BASE_SCORE,
    calculate_points,
    difficulty_multiplier,
    streak_multiplier,
)


class TestDifficultyMultiplier:
    def test_documented_multipliers(self):
        assert difficulty_multiplier("easy") == 1.0
        assert difficulty_multiplier("medium") == 1.5
        assert difficulty_multiplier("hard") == 2.0
        assert difficulty_multiplier("expert") == 3.0

    def test_unknown_difficulty_falls_back_to_medium(self):
        assert difficulty_multiplier("impossible") == 1.5
        assert difficulty_multiplier("") == 1.5


class TestStreakMultiplier:
    def test_no_bonus_below_three(self):
        assert streak_multiplier(0) == 1.0
        assert streak_multiplier(1) == 1.0
        assert streak_multiplier(2) == 1.0

    def test_bonus_thresholds(self):
        assert streak_multiplier(3) == 1.10
        assert streak_multiplier(4) == 1.10
        assert streak_multiplier(5) == 1.25
        assert streak_multiplier(9) == 1.25
        assert streak_multiplier(10) == 1.50
        assert streak_multiplier(25) == 1.50


class TestCalculatePoints:
    def test_base_plus_time_bonus_and_difficulty(self):
        # 100 + (10 - 3.4) * 10 = 166, then * 1.5 (medium)
        points = calculate_points(
            difficulty="medium", time_limit=10, response_time=3.4, streak=1, correct=True
        )
        assert points == 249

    def test_instant_answer_on_easy_gives_base_plus_full_time_bonus(self):
        # 100 + 10 * 10 = 200, * 1.0
        points = calculate_points(
            difficulty="easy", time_limit=10, response_time=0, streak=1, correct=True
        )
        assert points == BASE_SCORE + 100

    def test_running_out_of_time_keeps_only_base(self):
        points = calculate_points(
            difficulty="medium", time_limit=10, response_time=10, streak=1, correct=True
        )
        assert points == 150  # 100 * 1.5

    def test_over_time_cannot_create_extra_points(self):
        points = calculate_points(
            difficulty="medium", time_limit=10, response_time=999, streak=1, correct=True
        )
        assert points == 150

    def test_negative_response_time_is_treated_as_zero(self):
        points = calculate_points(
            difficulty="easy", time_limit=10, response_time=-5, streak=1, correct=True
        )
        assert points == 200

    def test_streak_bonus_is_applied(self):
        # 100 + 5 * 10 = 150, * 1.5 = 225, * 1.25 (streak 5) = 281.25 -> 281
        points = calculate_points(
            difficulty="medium", time_limit=10, response_time=5, streak=5, correct=True
        )
        assert points == 281

    def test_expert_multiplier(self):
        # 100 * 3.0 = 300
        points = calculate_points(
            difficulty="expert", time_limit=10, response_time=10, streak=1, correct=True
        )
        assert points == 300

    def test_wrong_answer_earns_nothing(self):
        points = calculate_points(
            difficulty="expert", time_limit=10, response_time=0, streak=10, correct=False
        )
        assert points == 0

    def test_points_are_whole_numbers(self):
        for response_time in (0, 0.3, 1.7, 4.4, 9.9):
            points = calculate_points(
                difficulty="hard",
                time_limit=10,
                response_time=response_time,
                streak=3,
                correct=True,
            )
            assert isinstance(points, int)