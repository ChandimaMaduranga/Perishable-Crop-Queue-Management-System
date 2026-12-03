#!/usr/bin/env bash

set -euo pipefail

BASE_URL="http://127.0.0.1:8081"

for attempt in $(seq 1 12); do

    echo "Health check attempt: $attempt"

    if curl -fsS --max-time 10 \
        "$BASE_URL/" > /dev/null &&

       HEALTH_MODE=$(
           curl -fsS --max-time 10 \
               "$BASE_URL/api/health" |
           python3 -c '
import json
import sys

data = json.load(sys.stdin)

if data.get("success") is not True:
    sys.exit(1)

if data.get("status") != "OK":
    sys.exit(1)

if "database" in data:
    if data["database"] != "OK":
        sys.exit(1)
    print("database-aware")
else:
    print("legacy")
'
       )
    then

        if [[ "$HEALTH_MODE" == "database-aware" ]]; then
            echo "Database-aware health check passed."
            echo "All health checks passed."
            exit 0
        fi

        if [[ "$HEALTH_MODE" == "legacy" ]] &&

           curl -fsS --max-time 10 \
               "$BASE_URL/api/dashboard" |
           python3 -c '
import json
import sys

data = json.load(sys.stdin)

sys.exit(0 if
    data.get("success") is True
    and isinstance(data.get("data"), dict)
    else 1)
'
        then
            echo "Legacy health check passed."
            echo "All health checks passed."
            exit 0
        fi

    fi

    sleep 5

done

echo "Deployment health checks failed."
exit 1
