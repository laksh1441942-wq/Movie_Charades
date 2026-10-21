# 🎬 MovieGuess

Hear it. Guess it. Prove it.

An audio movie-guessing game. You hear a short clip, pick the movie it came
from from four options, and earn points for speed, difficulty and streak.

This repository contains the complete MVP: a Flutter app talking to a FastAPI
backend backed by PostgreSQL.

---

## 1. Project overview

The game loop is:

```text
Start game
   ↓
Audio clue plays
   ↓
Four movie options appear
   ↓
Player picks one
   ↓
Instant feedback (correct / wrong)
   ↓
Points awarded
   ↓
Next question
   ↓
Final score screen
```

Built in the order the MVP requires: backend and database first, then the
Flutter client, then external API integrations.

---

## 2. Features

Implemented in the MVP:

- Dark cinematic UI with a large audio play button
- 10 questions per game, no duplicate questions inside one game
- Four options per question, shuffled every time
- 10-second countdown per question with automatic timeout
- Points for speed, difficulty and streak
- Instant feedback sheet with the correct movie and its dialogue
- Final score, accuracy, best streak and correct count
- Play Again and Home
- Swagger API docs at `/docs`

Deliberately not built yet (see [Roadmap](#15-future-roadmap)):
login, leaderboards, multiplayer, AI question generation, adaptive difficulty.

---

## 3. Tech stack

| Layer | Choice |
|---|---|
| Frontend | Flutter / Dart |
| Backend | Python + FastAPI |
| Database | PostgreSQL |
| ORM | SQLAlchemy 2 |
| Validation | Pydantic v2 |
| Movie metadata | TMDB API |
| Trailer metadata | KinoCheck API |
| Tests | pytest (backend), flutter test (frontend) |

---

## 4. Architecture

Three pieces, each with one job:

```text
┌──────────────┐   HTTP/JSON    ┌──────────────┐      SQLAlchemy       ┌─────────────┐
│   Flutter    │ ─────────────► │   FastAPI    │ ────────────────────► │ PostgreSQL  │
│   (client)   │ ◄───────────── │   (backend)  │ ◄──────────────────── │             │
└──────────────┘                └──────────────┘                       └─────────────┘
                                     │
                                     │ only when an import script runs
                                     ├──► TMDB API       (metadata)
                                     └──► KinoCheck API  (video metadata)
```

Rules that hold everywhere:

- **Secrets never leave the backend.** `TMDB_API_KEY`, `KINO_CHECK_API_KEY`
  and `DATABASE_URL` are read only by FastAPI. The Flutter app has no API keys
  and talks only to this backend.
- **External APIs are isolated.** All TMDB code is in `tmdb_service.py`, all
  KinoCheck code is in `kinocheck_service.py`. If either API changes, only that
  file changes.
- **Scoring lives in one file.** `scoring_service.py` is the only place points
  are calculated.
- **Game logic lives in services.** Route functions validate input and call a
  service. They do not contain game rules.
- **State lives in one place.** `GameController` holds the current game on the
  client; screens read from it.

### Data model

```text
Movie ─┬─ Dialogue ──── Question
       └─ MovieVideo          ▲
                              │
Game ──── GameAnswer ─────────┘
```

- A **Movie** can have many Dialogues and many MovieVideos.
- A **Dialogue** is one audio clue and belongs to one movie.
- A **Question** is a four-option question built on one dialogue.
- A **Game** is one play-through; each **GameAnswer** row records one question
  served in that game.

### Where the answer key lives

`questions.correct_option` is never sent to the client. `QuestionOut` has no
field for it at all, so it cannot leak by accident. The answer is returned only
in the response to `POST /api/game/answer`, after the player commits.

Because the backend shuffles options, it stores the shuffle order
(`GameAnswer.option_order`) on the served question. That is how the player's
1-4 selection is mapped back to the stored option. Without this, a shuffled
display would break grading.

---

## 5. Folder structure

```text
MovieGuesser/
├── docker-compose.yml        # PostgreSQL for local dev
├── backend/
│   ├── app/
│   │   ├── main.py           # app factory, routers, error handlers
│   │   ├── config.py         # settings + .env loading
│   │   ├── database.py       # engine, session, Base
│   │   ├── models/           # SQLAlchemy models
│   │   │   ├── movie.py
│   │   │   ├── dialogue.py
│   │   │   ├── question.py
│   │   │   ├── game.py
│   │   │   └── movie_video.py
│   │   ├── schemas/          # Pydantic request/response models
│   │   │   ├── movie.py
│   │   │   ├── question.py
│   │   │   ├── answer.py
│   │   │   └── game.py
│   │   ├── routes/           # HTTP layer only
│   │   │   ├── health.py
│   │   │   ├── game.py
│   │   │   └── movies.py
│   │   ├── services/         # all business logic
│   │   │   ├── game_service.py
│   │   │   ├── question_service.py
│   │   │   ├── scoring_service.py
│   │   │   ├── tmdb_service.py
│   │   │   └── kinocheck_service.py
│   │   ├── static/audio/     # generated placeholder clips
│   │   └── utils/helpers.py
│   ├── scripts/
│   │   ├── seed_database.py
│   │   ├── import_tmdb_movies.py
│   │   ├── import_kinocheck_videos.py
│   │   └── smoke_test.py
│   ├── tests/                # pytest suite
│   ├── .env.example
│   ├── requirements.txt
│   └── pytest.ini
└── frontend/
    ├── lib/
    │   ├── main.dart
    │   ├── screens/
    │   │   ├── home_screen.dart
    │   │   ├── game_screen.dart
    │   │   ├── result_screen.dart
    │   │   ├── final_result_screen.dart
    │   │   └── how_to_play_screen.dart
    │   ├── widgets/
    │   │   ├── answer_button.dart
    │   │   ├── audio_player.dart
    │   │   ├── score_display.dart
    │   │   ├── timer_display.dart
    │   │   ├── question_header.dart
    │   │   └── game_scope.dart
    │   ├── models/
    │   │   ├── movie.dart
    │   │   ├── question.dart
    │   │   └── game_result.dart
    │   ├── services/
    │   │   ├── api_service.dart
    │   │   ├── audio_service.dart
    │   │   └── game_controller.dart
    │   └── theme/app_theme.dart
    ├── test/widget_test.dart
    ├── integration_test/
    │   └── app_test.dart       # end-to-end play-through (needs the backend)
    └── pubspec.yaml
```

---

## 6. Environment variables

```bash
cd backend
cp .env.example .env
```

| Variable | Required | Purpose |
|---|---|---|
| `DATABASE_URL` | yes | PostgreSQL connection string |
| `QUESTIONS_PER_GAME` | no | Questions per game (default 10) |
| `DEFAULT_TIME_LIMIT` | no | Seconds per question (default 10) |
| `TMDB_API_KEY` | only for the TMDB import | Movie metadata import |
| `KINO_CHECK_API_KEY` | only for the KinoCheck import | Trailer metadata import |
| `EXTERNAL_API_TIMEOUT` | no | Timeout for external calls (default 10s) |
| `EXTERNAL_API_RETRIES` | no | Retry attempts (default 2) |

`.env` is gitignored. Never commit real keys.

---

## 7. PostgreSQL setup

**Option A — Docker (no install needed)**

```bash
docker compose up -d
docker compose ps        # wait until it reports healthy
```

**Option B — existing local PostgreSQL**

```sql
CREATE ROLE movieguess LOGIN PASSWORD 'movieguess';
CREATE DATABASE movieguess OWNER movieguess;
```

The tests create a separate `movieguess_test` database, so the role needs
`CREATEDB`:

```sql
ALTER ROLE movieguess CREATEDB;
```

Then set `DATABASE_URL` in `backend/.env` to match.

---

## 8. Backend setup

```bash
cd backend
python -m venv .venv
source .venv/bin/activate      # Windows: .venv\Scripts\activate
pip install -r requirements.txt

cp .env.example .env           # then edit DATABASE_URL

python scripts/seed_database.py
uvicorn app.main:app --reload
```

The API is at http://127.0.0.1:8000 and Swagger docs at http://127.0.0.1:8000/docs

`seed_database.py` inserts 10 movies, 20 dialogues and 30 questions, and
generates 20 short placeholder audio tones so the game works immediately with
no API keys. Re-running it is safe; pass `--reset` to wipe and rebuild.

---

## 9. Flutter setup

```bash
cd frontend
flutter pub get
flutter run
```

The app defaults to `http://localhost:8000`. Point it somewhere else with a
dart-define:

```bash
# iOS simulator or macOS
flutter run --dart-define=API_BASE_URL=http://localhost:8000

# Android emulator (10.0.2.2 is the host machine)
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000

# Physical device on the same Wi-Fi
flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8000
```

Plain HTTP to a local server is allowed in debug builds only. Android has
`usesCleartextTraffic` in the debug manifest, iOS has `NSAllowsLocalNetworking`
in `Info.plist`. When you deploy with HTTPS, remove those.

---

## 10. Running the project

```bash
# Terminal 1
docker compose up -d
cd backend && source .venv/bin/activate
python scripts/seed_database.py
uvicorn app.main:app --reload

# Terminal 2
cd frontend && flutter run
```

Check the whole loop without Flutter:

```bash
cd backend
python scripts/smoke_test.py
```

This starts a game, plays all ten questions, fetches audio, prints each
answer and the final summary, and checks the error format.

### Tests

```bash
# Backend: 91 unit and API tests, no external services needed
cd backend && python -m pytest

# Frontend: models and widgets, no backend needed
cd frontend && flutter test

# Frontend end-to-end: taps through a real 10-question game on a device or
# simulator. Needs the backend running.
cd frontend && flutter test integration_test/app_test.dart -d <device-id>
```

`flutter test integration_test/app_test.dart` drives the actual app: it starts a
game, answers every question, checks the result sheet and final summary, then
replays and returns home. Use it after UI changes; it catches problems widget
tests cannot, like buttons that render off screen or actions that fire before
their data arrives.

---

## 11. API documentation

Interactive docs at `/docs`, schema at `/openapi.json`.

| Method | Endpoint | Purpose |
|---|---|---|
| `GET` | `/api/health` | Status, DB connectivity, content counts, which keys are configured (booleans only) |
| `POST` | `/api/game/start` | Create a game, returns `game_id` |
| `GET` | `/api/game/question?game_id=` | Next question, no answer key. Optional `difficulty=` filter |
| `POST` | `/api/game/answer?game_id=` | Grade an answer |
| `POST` | `/api/game/finish` | Close the game, return the summary |
| `GET` | `/api/game/stats` | Best score and games played |
| `GET` | `/api/movies` | List movies (`limit`, `offset`) |
| `GET` | `/api/movies/search?q=` | Search by title |
| `GET` | `/api/movies/{id}` | One movie |
| `GET` | `/api/movies/{id}/videos` | Stored KinoCheck metadata, or `?fetch=true` for live |
| `GET` | `/static/audio/{file}` | Placeholder audio clips |

Example flow:

```bash
GAME=$(curl -s -X POST localhost:8000/api/game/start | python3 -c "import sys,json;print(json.load(sys.stdin)['game_id'])")

curl -s "localhost:8000/api/game/question?game_id=$GAME"
# {"question":{"question_id":9,"dialogue_id":9,
#  "audio_url":"/static/audio/placeholder_09.wav",
#  "options":["The Godfather","Interstellar","The Dark Knight","Inception"],
#  "difficulty":"medium","category":"hollywood",
#  "question_number":1,"total_questions":10,"time_limit":10},
#  "has_next":true,"message":null}

curl -s -X POST "localhost:8000/api/game/answer?game_id=$GAME" \
  -H 'Content-Type: application/json' \
  -d '{"question_id":9,"selected_option":2,"response_time":3.4}'
# {"correct":false,"correct_option":4,"correct_text":"Inception","points":0,
#  "score":0,"streak":0,"explanation":"Your mind is the scene of the crime."}

Send `"selected_option": 0` when the timer runs out with no tap. It is always
graded wrong and costs no points.

curl -s -X POST localhost:8000/api/game/finish \
  -H 'Content-Type: application/json' -d "{\"game_id\":\"$GAME\"}"
```

### Scoring

```text
base       = 100 + (time_limit - response_time) × 10
difficulty = easy 1.0 | medium 1.5 | hard 2.0 | expert 3.0
streak     = 1.0 | +10% at 3 | +25% at 5 | +50% at 10
points     = round(base × difficulty × streak)
```

A wrong answer scores 0 and resets the streak. The streak multiplier uses the
streak *after* the current answer, so the third correct answer in a row is the
first that earns +10%. All of this lives in
`backend/app/services/scoring_service.py` and nowhere else.

`correct_option` in the answer response is a **display position** (1-4 as shown
on screen), not the stored index. The backend translates it through the stored
shuffle, so the client can highlight the right button directly.

### Errors

Failures use one shape, with no stack traces sent to the client:

```json
{ "success": false, "message": "Question not found" }
```

Status codes: `404` not found, `409` already answered or game finished, `422`
invalid payload, `502` external API failure, `503` database error, `500`
unexpected (logged server-side only).

---

## 12. TMDB setup

1. Create a free account at https://www.themoviedb.org
2. Request an API key in account settings
3. Put it in `backend/.env`:

```bash
TMDB_API_KEY=your_key_here
```

4. Import movies:

```bash
cd backend
python scripts/import_tmdb_movies.py --popular 1 --limit 30
python scripts/import_tmdb_movies.py --search "3 Idiots"
python scripts/import_tmdb_movies.py --year 1994 --limit 20
```

Movies are matched on `tmdb_id`, so re-running updates existing rows instead
of creating duplicates. `--no-cast` skips the credits call and is roughly twice
as fast.

**Important:** TMDB gives you rich movie *metadata*. It does not give you
dialogue audio. Audio still comes from `dialogues.audio_url`.

---

## 13. KinoCheck setup

1. Request an API key at https://www.kinocheck.de/api
2. Put it in `backend/.env`:

```bash
KINO_CHECK_API_KEY=your_key_here
```

3. Import video metadata:

```bash
cd backend
python scripts/import_kinocheck_videos.py --limit 10
python scripts/import_kinocheck_videos.py --type trailer --limit 5
```

**This script stores metadata only.** It saves video ids, titles, types,
runtimes and public embed/watch URLs. It never downloads video files. KinoCheck
exposes its data through embedded players; use what you are licensed to use.

KinoCheck is a separate system from movie dialogue audio. It supplies trailer,
clip and featurette metadata for future visual game modes.

---

## 14. Troubleshooting

**`connection refused` / `Cannot reach the server`**
The backend is not running, or the app points at the wrong host.
Check `curl localhost:8000/api/health`. From Android emulator use
`http://10.0.2.2:8000`, not `localhost`.

**`password authentication failed for user "movieguess"`**
`DATABASE_URL` in `backend/.env` does not match your local PostgreSQL. Check
with `psql -l` and create the user and database using the commands in section 7.

**`could not translate host name` or `no pg_hba.conf entry`**
PostgreSQL is not accepting connections from that host. For local dev, edit
`pg_hba.conf` to allow `127.0.0.1` with `md5` or `trust`, then reload with
`pg_ctl reload`.

**`relation "movies" does not exist`**
Tables were never created. Run `python scripts/seed_database.py`, or start the
API with `DEBUG=true` which creates tables on startup.

**"No questions left in the pool"**
The database has fewer questions than `QUESTIONS_PER_GAME`. Lower the setting or
run the seed script.

**`Movie 'N' has no tmdb_id`**
That movie came from the seed script. Run the TMDB import to attach real ids.

**KinoCheck returns 401/403 or looks empty**
Check `KINO_CHECK_API_KEY` in `.env` and confirm your plan is active. The
service sends `x-api-key`, `Api-Key` and a `Bearer` token at once to cover the
different header names KinoCheck uses per plan. If the response shape differs
from `{"videos": [...]}`, the importer logs `none` for that movie and carries
on; check the live response at https://api.kinocheck.de/ and adjust
`_extract_videos` in `kinocheck_service.py`.

**`TMDB rejected the API key (401)`**
The key in `.env` is wrong or not yet active. TMDB keys can take a few minutes
after approval.

**Audio does not play**
Placeholder clips are `.wav` from `/static/audio`. Confirm
`curl -I localhost:8000/static/audio/placeholder_01.wav` returns 200. Real
devices also need the audio URL to be reachable from the device, not `localhost`.

**Flutter build fails after pulling**
Run `flutter pub get` in `frontend/`, and `pip install -r requirements.txt` in
`backend/`.

**Port 8000 already in use**
`uvicorn app.main:app --reload --port 8001`, then pass the matching
`API_BASE_URL`.

**Tests fail with database permission errors**
The role needs `CREATEDB`: `ALTER ROLE movieguess CREATEDB;`

---

## 15. Future roadmap

Architecture already accommodates these; none are implemented.

- **Auth** — `users` / `profiles` tables, existing `games` rows can gain a
  `user_id`
- **Leaderboards** — Redis for live scores, PostgreSQL for history
- **Multiplayer** — FastAPI WebSockets; the current game loop maps directly onto
  a round-based room
- **AI question generation** — new `services/ai_question_service.py` for wrong
  options, hints and difficulty
- **Adaptive difficulty** — track correctness, response time and skill, then
  feed `difficulty` into `question_service.select_question`
- **Movie DNA** — favourite genre, era and actors for personalisation
- **More modes** — trailer clips (`MovieVideo` is already stored), soundtrack,
  poster, speed and streak modes

---

## 16. About the audio

The repository ships generated sine-tone placeholders, created by
`scripts/seed_database.py`. No copyrighted movie audio is downloaded or
included.

To use real audio legally, point `dialogues.audio_url` at clips you own or are
licensed for: licensed dialogue recordings, original recordings, permitted
clips, or object storage URLs. Nothing else needs to change: `AudioService`
loads any URL the backend returns.