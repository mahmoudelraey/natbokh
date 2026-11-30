#!/usr/bin/env bash
# Deploy the latest main: pull, rebuild changed images, restart.
# Same flow as FieldOps. The API starts first (Flyway migrations), then the web/admin.
#   /opt/natbokh/app/deploy/deploy.sh
set -euo pipefail
DEPLOY_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$DEPLOY_DIR/.."

git pull --ff-only
cd "$DEPLOY_DIR"
[ -f .env ] || { echo "Missing $DEPLOY_DIR/.env (copy .env.example and fill it in)"; exit 1; }
COMPOSE="docker compose -f docker-compose.yml"

$COMPOSE build
$COMPOSE up -d db
$COMPOSE up -d api
echo "Waiting for the API (migrations)..."
status=""
for i in $(seq 1 60); do
  status="$(docker inspect -f '{{.State.Health.Status}}' "$($COMPOSE ps -q api)" 2>/dev/null || true)"
  [ "$status" = "healthy" ] && break
  sleep 5
done
[ "$status" = "healthy" ] || { echo "api not healthy — check: $COMPOSE logs api"; exit 1; }
$COMPOSE up -d
docker image prune -f >/dev/null
$COMPOSE ps
