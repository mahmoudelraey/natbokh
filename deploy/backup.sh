#!/usr/bin/env bash
# Database + uploaded photos backup, keeps the last 14 days:
#   /opt/natbokh/backups/natbokh-YYYY-MM-DD_HHMM.sql.gz and images-YYYY-MM-DD_HHMM.tar.gz
#   /opt/natbokh/app/deploy/backup.sh
# Daily at 03:30 (crontab -e):
#   30 3 * * * /opt/natbokh/app/deploy/backup.sh >> /opt/natbokh/backups/backup.log 2>&1
set -euo pipefail
DEPLOY_DIR="$(cd "$(dirname "$0")" && pwd)"
BACKUP_DIR="${BACKUP_DIR:-/opt/natbokh/backups}"
mkdir -p "$BACKUP_DIR"
cd "$DEPLOY_DIR"
file="$BACKUP_DIR/natbokh-$(date +%F_%H%M).sql.gz"
docker compose -f docker-compose.yml exec -T db pg_dump -U natbokh natbokh | gzip > "$file"
images="$BACKUP_DIR/images-$(date +%F_%H%M).tar.gz"
docker compose -f docker-compose.yml exec -T api tar -czf - -C /data images > "$images"
find "$BACKUP_DIR" \( -name 'natbokh-*.sql.gz' -o -name 'images-*.tar.gz' \) -mtime +14 -delete
echo "$(date '+%F %T') backup ok: $file ($(du -h "$file" | cut -f1)), $images ($(du -h "$images" | cut -f1))"
