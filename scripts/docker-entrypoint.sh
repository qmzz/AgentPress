#!/bin/sh
# Design: github.com/qmzz
#
# Container entrypoint. Brings the database up to date before the process starts
# so a fresh install and an image upgrade both work without a separate manual
# migration step. One command (`docker compose up -d`) is enough.
#
#   RUN_MIGRATIONS=true   (default) run scripts/migrate.mjs, then start the CMD
#   RUN_MIGRATIONS=false  skip migrations (e.g. the worker container, which
#                         shares the image but must not race the app's migration)
#
# A failing migration exits non-zero, so the container restarts and the failure
# is visible instead of surfacing later as every write returning 500.
set -e

if [ "${RUN_MIGRATIONS:-true}" = "true" ]; then
  echo "[entrypoint] applying database migrations..."
  node scripts/migrate.mjs
else
  echo "[entrypoint] RUN_MIGRATIONS=false; skipping database migrations"
fi

exec "$@"
