FROM ubuntu:24.04 AS flutter-build

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        git \
        libglu1-mesa \
        unzip \
        xz-utils \
        zip \
    && rm -rf /var/lib/apt/lists/*

RUN git clone --depth 1 --branch stable https://github.com/flutter/flutter.git /opt/flutter
ENV PATH="/opt/flutter/bin:${PATH}"
ENV CI=true
ENV TAR_OPTIONS=--no-same-owner

WORKDIR /build
COPY frontend/pubspec.yaml ./
RUN flutter pub get
COPY frontend/ ./
RUN flutter build web --release --dart-define=API_BASE_URL=

FROM python:3.13-slim AS app

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    DEBUG=false

WORKDIR /app
COPY backend/requirements.txt ./requirements.txt
RUN pip install --no-cache-dir -r requirements.txt
COPY backend/ ./
COPY --from=flutter-build /build/build/web ./app/web

CMD ["sh", "-c", "python scripts/import_frames.py --manifest data/frames.csv && exec uvicorn app.main:app --host 0.0.0.0 --port ${PORT:-10000}"]
