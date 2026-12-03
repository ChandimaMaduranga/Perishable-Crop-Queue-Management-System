#!/usr/bin/env bash

set -euo pipefail
umask 077

DEPLOY_DIR="/opt/cropqueue"
CD_DIR="$DEPLOY_DIR/cd"

BUILD_FILE="$DEPLOY_DIR/.current-build"
PENDING_FILE="$DEPLOY_DIR/.pending-build"

cd "$DEPLOY_DIR"

exec 8>"$DEPLOY_DIR/.auto-cd.lock"

if ! flock -n 8; then
    echo "Another CD operation is running."
    exit 0
fi

if [[ -e "$PENDING_FILE" ]]; then
    echo "Unfinished deployment detected."
    echo "Manual recovery required."
    exit 1
fi

if [[ ! -s "$BUILD_FILE" ]]; then
    echo "Current build metadata is missing."
    exit 1
fi

CURRENT_BUILD=$(cat "$BUILD_FILE")

echo "Checking for new CropQueue releases..."

RELEASE=$(bash "$CD_DIR/fetch-release.sh")

NEW_BUILD=$(printf '%s\n' "$RELEASE" |
    sed -n 's/^build=//p')

BACKEND=$(printf '%s\n' "$RELEASE" |
    sed -n 's/^backend=//p')

FRONTEND=$(printf '%s\n' "$RELEASE" |
    sed -n 's/^frontend=//p')

if bash "$CD_DIR/check-build.sh" \
    "$CURRENT_BUILD" "$NEW_BUILD"
then
    echo "New verified release detected."
else
    RC=$?

    if [[ "$RC" -eq 10 ]]; then
        echo "No newer release available."
        exit 0
    fi

    exit "$RC"
fi

echo "Checking existing application..."

bash "$CD_DIR/healthcheck.sh"

echo "Creating database backup..."

bash "$CD_DIR/backup-db.sh"

printf '%s\n' "$NEW_BUILD" > "$PENDING_FILE"

echo "Deploying build ci-$NEW_BUILD..."

if bash "$CD_DIR/deploy.sh" \
    "$BACKEND" "$FRONTEND" &&
    bash "$CD_DIR/healthcheck.sh"
then
    mv -f "$PENDING_FILE" "$BUILD_FILE"

    echo "Running backup retention..."

    if ! python3 "$CD_DIR/retention.py" --apply; then
        echo "WARNING: Backup retention failed." >&2
    fi

    echo "Deployment completed successfully."
    echo "Current build: ci-$NEW_BUILD"
else
    echo "Deployment failed."
    echo "Check rollback status and application health."
    echo "Further deployments blocked pending recovery."

    exit 1
fi
