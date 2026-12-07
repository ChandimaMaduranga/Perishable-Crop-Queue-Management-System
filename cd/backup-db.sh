#!/usr/bin/env bash

set -euo pipefail
umask 077

BACKUP_DIR="/opt/cropqueue/backups"

install -d -m 0700 "$BACKUP_DIR"

STAMP=$(date -u +%Y%m%dT%H%M%SZ)

TEMP=$(mktemp "$BACKUP_DIR/cropqueue-$STAMP-XXXXXX.tmp")
BACKUP="${TEMP%.tmp}.sql.gz"

trap 'rm -f -- "$TEMP"' EXIT

echo "Creating CropQueue database backup..."

docker exec cropqueue-db sh -c '
    export MYSQL_PWD="$MYSQL_PASSWORD"

    exec mysqldump \
      --single-transaction \
      --quick \
      --no-tablespaces \
      --set-gtid-purged=OFF \
      -u "$MYSQL_USER" \
      "$MYSQL_DATABASE"
' | gzip > "$TEMP"

gzip -t "$TEMP"

mv "$TEMP" "$BACKUP"

echo "Database backup completed successfully."

ls -lh "$BACKUP"
