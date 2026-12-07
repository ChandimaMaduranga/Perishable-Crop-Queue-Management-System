#!/usr/bin/env bash

set -euo pipefail
umask 077

BACKUP="${1:?Backup file required}"
CID=""

cleanup() {
    if [[ -n "$CID" ]]; then
        docker rm -f -v "$CID" >/dev/null 2>&1 || true
    fi
}

trap cleanup EXIT

test -s "$BACKUP"
gzip -t "$BACKUP"

AVAILABLE=$(awk '/MemAvailable:/ {print $2}' /proc/meminfo)

if (( AVAILABLE < 1000000 )); then
    echo "Insufficient available memory. Test stopped."
    exit 1
fi

IMAGE=$(docker inspect \
    --format '{{.Image}}' cropqueue-db)

export MYSQL_ROOT_PASSWORD
MYSQL_ROOT_PASSWORD=$(openssl rand -hex 32)

echo "Starting isolated MySQL test container..."

CID=$(docker run -d --rm \
    --pull never \
    --network none \
    --memory 768m \
    --cpus 0.5 \
    -e MYSQL_ROOT_PASSWORD \
    -e MYSQL_DATABASE=cropqueue_restore_test \
    "$IMAGE" \
    --innodb-buffer-pool-size=64M \
    --performance-schema=OFF)

unset MYSQL_ROOT_PASSWORD

query() {
    docker exec -i "$CID" sh -c '
        export MYSQL_PWD="$MYSQL_ROOT_PASSWORD"
        exec mysql --protocol=TCP -h127.0.0.1 \
          -u root cropqueue_restore_test "$@"
    ' sh "$@"
}

READY=0

for attempt in $(seq 1 60); do
    if query -e "SELECT 1;" >/dev/null 2>&1; then
        READY=1
        break
    fi
    sleep 3
done

test "$READY" -eq 1

echo "Restoring database backup..."

gzip -dc "$BACKUP" | query

echo "Verifying restored tables..."

query -e "SHOW TABLES;"

COUNT=$(query -N -B -e "
SELECT COUNT(*)
FROM information_schema.tables
WHERE table_schema = 'cropqueue_restore_test'
AND table_name IN ('users', 'crop_batches', 'distributions');
")

test "$COUNT" -eq 3

query -e "
SELECT COUNT(*) AS users FROM users;
SELECT COUNT(*) AS crop_batches FROM crop_batches;
SELECT COUNT(*) AS distributions FROM distributions;
SELECT id, role, status FROM users;
"

echo "Database restore test PASSED."
echo "Removing temporary test container."
