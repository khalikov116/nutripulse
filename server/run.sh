#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

if [ ! -f ".env" ] && [ -f ".env.example" ]; then
  cp .env.example .env
  echo "Создан файл .env из .env.example (добавьте GEMINI_API_KEY для распознавания фото)."
fi

if [ -f ".env" ]; then
  set -a
  source .env
  set +a
fi

exec uv run uvicorn app.main:app --host "${HOST:-0.0.0.0}" --port "${PORT:-8000}" --reload
