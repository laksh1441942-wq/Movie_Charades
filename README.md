# MovieGuess

A movie-guessing game: play solo or create/join a room with friends, study a
randomly selected frame, and guess its movie title.

The app is Flutter, the API is FastAPI, and game/frame metadata is stored in
PostgreSQL. The repository includes sixteen original generated placeholder
illustrations for testing the gameplay flow; they are not movie stills. It
does not include movie files or copyrighted footage. Add only footage and
frames you have permission to use.

## Solo game

1. The backend picks an unused frame at random for the current game.
2. Flutter displays the frame without movie title or answer metadata.
3. The player types a movie title.
4. The backend grades the answer and returns the movie title and score.
5. The game continues until it reaches the frame pool or the configured game
   length.

Players do not select timestamps. Timestamps are selected while preparing the
local frame set and are retained as source metadata.

## Multiplayer

1. A host creates a room and shares the six-character room code.
2. Friends join with the code and a unique player name; the host starts once at
   least two players are in the room.
3. Everyone sees the same randomly selected frame and has 60 seconds to submit
   unlimited guesses. Guesses appear in the shared chat.
4. Correct guesses appear in chat only as “Guessed correctly!”—the movie title
   is hidden until the round scoreboard.
5. Correct players earn descending points by answer order. For a room with
   `N` players, the first correct answer earns `N * 100` points, the second
   earns `(N - 1) * 100`, and so on. Wrong guesses earn no points.
6. If everyone guesses correctly before the 60 seconds are up, the round timer
   ends early. Round scores are shown for five seconds before the next image.
   After the last frame, the final leaderboard shows total scores.

Room state and timers are authoritative on the backend; clients poll every
second so chat, scores, and round changes stay synchronized.

## Add your own authorized frames

Install `ffmpeg` and `ffprobe`, and keep the source video outside the repository.
The helper extracts random stills locally; it does not download or copy the
source movie. Each extracted frame is saved under
`backend/app/static/frames/`, and its movie/license information is added to
`backend/data/frames.csv`.

From `backend/`:

```bash
python scripts/extract_frames.py \
  --video /path/to/authorized-movie.mp4 \
  --title "Movie Title" \
  --count 10 \
  --license "Public domain" \
  --source-url "https://example.org/rights" \
  --attribution "Creator or archive credit, if required"
python scripts/import_frames.py --manifest data/frames.csv
```

`--license` must describe the actual rights basis for the source. Check the
license item-by-item and include required attribution. A free download or
noncommercial use does not by itself grant permission. The manifest columns are
`movie_title`, `image_path`, `license`, `source_url`, `attribution`,
`source_timestamp_ms`, `difficulty`, and `category`.

The importer verifies that each image exists under `backend/app/static/` and
stores its rights metadata with the frame. It never imports a full movie file.
Attribution and source/license information are shown alongside each frame in
the game. The manifest is the active frame list: re-importing it disables
previously imported frames that were removed from the manifest, while
preserving their historical game records.
If you already extracted stills, put them in `backend/app/static/frames/` and
create equivalent manifest rows instead.

## Run locally

Start PostgreSQL with Docker:

```bash
docker compose up -d
```

Configure the backend:

```bash
cd backend
cp .env.example .env
# Set DATABASE_URL in .env to your local PostgreSQL connection.
pip install -r requirements.txt
```

The repository includes sixteen generated demo placeholders and the matching
`data/frames.csv` manifest. They are fictional scenes, not real movie frames.
Import them from `backend/` to try the game flow:

```bash
python scripts/import_frames.py --manifest data/frames.csv
```

Without imported frames, a game cannot start until there is at least one
active frame.

Start the backend:

```bash
cd backend
uvicorn app.main:app --reload
```

The API is at `http://127.0.0.1:8000`; interactive docs are at `/docs`.
`POST /api/game/start` returns a clear error if there are no imported frames.
The game length is the smaller of `QUESTIONS_PER_GAME` (default 10) and the
number of active frames.

Run the Flutter app in another terminal:

```bash
cd frontend
flutter pub get
flutter run --dart-define=API_BASE_URL=http://localhost:8000
```

For Android emulators, use `http://10.0.2.2:8000` as the API base URL.

### Play multiplayer on physical phones

Connect both phones and the development computer to the same Wi-Fi network.
Start the backend so it accepts connections from the local network:

```bash
cd backend
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```

Find the computer's Wi-Fi IP (on macOS, try `ipconfig getifaddr en0`) and use
that address on both phones. Replace `<MAC-LAN-IP>` with the IP shown by the
command; `127.0.0.1` would point to the phone itself:

```bash
cd frontend
flutter run -d <device-id> \
  --dart-define=API_BASE_URL=http://<MAC-LAN-IP>:8000
```

On one phone, choose **Play with Friends**, enter a name, and create a room.
Share the displayed six-character code. On the other phone, choose **Play with
Friends**, enter a different name and the code, then join. The host can start
once both players appear in the lobby.

## Deploy a public web version on Render

The root `Dockerfile` builds Flutter Web and the FastAPI backend into one
service, serves both from the same origin, and imports the bundled demo frames
when the service starts. `render.yaml` defines that web service and its
PostgreSQL database.

1. Push the project to a GitHub branch that Render can access.
2. In Render, choose **New → Blueprint**, connect the repository, and select
   the branch containing `render.yaml`.
3. Review the services and create the Blueprint. Both services use Render's
   free tier; no API keys are needed for the demo frames.
4. Open the deployed `movieguess` service URL and share it with friends. Create
   a room, share the code, and have friends join from that same URL.

Render's free web service can sleep after 15 minutes without traffic, so its
first request after sleeping may take about a minute. A free Render PostgreSQL
database expires 30 days after creation; upgrade it before expiry to keep its
data. See [Render's free instance limits](https://render.com/docs/free).

## API

| Method | Endpoint | Purpose |
|---|---|---|
| `GET` | `/api/health` | API, database, movie, and frame counts |
| `POST` | `/api/game/start` | Start a solo frame-guessing game |
| `GET` | `/api/game/question?game_id=` | Get the next random frame |
| `POST` | `/api/game/answer?game_id=` | Submit a typed title (`frame_id`, `answer`, `response_time`) |
| `POST` | `/api/game/finish` | Finish and summarize a game |
| `GET` | `/api/game/stats` | Best finished score |
| `GET` | `/static/frames/{file}` | Serve an imported frame image |

The question payload contains a frame id, image URL, and a
masked title hint that preserves word breaks without revealing the movie title.
The answer is revealed only after submission.

### Multiplayer endpoints

| Method | Endpoint | Purpose |
|---|---|---|
| `POST` | `/api/multiplayer/rooms` | Create a room and host player |
| `POST` | `/api/multiplayer/rooms/{code}/join` | Join a waiting room |
| `POST` | `/api/multiplayer/rooms/{code}/start` | Host starts the game |
| `GET` | `/api/multiplayer/rooms/{code}` | Poll room, round, chat, and score state |
| `POST` | `/api/multiplayer/rooms/{code}/guesses` | Submit a guess |

Room-state and guess requests use the `X-Player-Token` header returned when
creating or joining a room.

## Tests

```bash
(cd backend && python -m pytest)
(cd frontend && flutter analyze --no-fatal-infos)
(cd frontend && flutter test)
```

The integration test needs a running backend and at least 10 imported frames:

```bash
cd frontend && flutter test integration_test/app_test.dart -d <device-id>
```
