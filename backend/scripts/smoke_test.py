"""End-to-end smoke test against a running API.

Usage:
    python scripts/smoke_test.py
    API_BASE_URL=http://127.0.0.1:8011 python scripts/smoke_test.py

Exercises the full game loop with plain HTTP so it works in any terminal.
"""

import json
import os
import sys
import urllib.error
import urllib.request

BASE_URL = os.getenv("API_BASE_URL", "http://127.0.0.1:8000")


def call(method: str, path: str, payload: dict | None = None) -> dict:
    """Small urllib wrapper so the script needs no extra dependency."""
    url = f"{BASE_URL}{path}"
    data = json.dumps(payload).encode() if payload is not None else None
    request = urllib.request.Request(url, data=data, method=method)
    if data:
        request.add_header("Content-Type", "application/json")

    try:
        with urllib.request.urlopen(request, timeout=10) as response:
            return json.loads(response.read())
    except urllib.error.HTTPError as exc:
        print(f"  HTTP {exc.code}: {exc.read().decode()}")
        raise


def main() -> None:
    print("1. Health check")
    health = call("GET", "/api/health")
    print(f"   status={health['status']} db={health['database']} content={health['content']}")

    print("\n2. Start game")
    game = call("POST", "/api/game/start")
    game_id = game["game_id"]
    total = game["total_questions"]
    print(f"   game_id={game_id} total={total} time_limit={game['time_limit']}s")

    print("\n3. Play all questions")
    seen_questions: list[int] = []
    for number in range(1, total + 1):
        served = call("GET", f"/api/game/question?game_id={game_id}")
        if not served["has_next"]:
            print(f"   no more questions: {served['message']}")
            break

        question = served["question"]
        qid = question["question_id"]
        assert "correct_option" not in question, "Answer leaked before submitting!"
        seen_questions.append(qid)

        # Answer option 1 every time; we do not know the right answer on purpose.
        answer = call(
            "POST",
            f"/api/game/answer?game_id={game_id}",
            {"question_id": qid, "selected_option": 1, "response_time": 3.4},
        )
        print(
            f"   Q{number}/{total} id={qid} diff={question['difficulty']:6s} "
            f"correct={str(answer['correct']):5s} +{answer['points']:4d} "
            f"score={answer['score']:5d} streak={answer['streak']} "
            f"-> {answer['correct_text']}"
        )

    duplicates = len(seen_questions) - len(set(seen_questions))
    print(f"\n   duplicate questions in this game: {duplicates} (expected 0)")

    print("\n4. Finish game")
    result = call("POST", "/api/game/finish", {"game_id": game_id})
    print(f"   {json.dumps(result)}")

    print("\n5. Stats")
    print(f"   {json.dumps(call('GET', '/api/game/stats'))}")

    print("\n6. Error handling")
    try:
        call("GET", "/api/game/question?game_id=does-not-exist")
    except urllib.error.HTTPError as exc:
        print(f"   unknown game -> HTTP {exc.code} {exc.read().decode()}")

    print("\n7. Movies")
    movies = call("GET", "/api/movies?limit=3")
    print(f"   {len(movies)} movies, first: {movies[0]['title']} ({movies[0]['year']})")
    search = call("GET", "/api/movies/search?q=dark")
    print(f"   search 'dark' -> {[m['title'] for m in search['results']]}")

    print("\nAll checks passed.")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:  # noqa: BLE001
        print(f"\nFAILED: {exc}", file=sys.stderr)
        sys.exit(1)