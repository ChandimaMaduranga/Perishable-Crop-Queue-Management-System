#!/usr/bin/env bash

set -euo pipefail
umask 077

DEPLOY_DIR="/opt/cropqueue"
CURRENT="$DEPLOY_DIR/.release.env"

cd "$DEPLOY_DIR"

exec 9>"$DEPLOY_DIR/.cd.lock"

if ! flock -n 9; then
    echo "Another deployment is running."
    exit 1
fi

if [[ $# -ne 2 ]]; then
    echo "Two verified image references are required."
    exit 1
fi

BACKEND_IMAGE="$1"
FRONTEND_IMAGE="$2"

if [[ ! "$BACKEND_IMAGE" =~ ^chandima0925/cropqueue-backend@sha256:[a-f0-9]{64}$ ]]; then
    echo "Invalid backend image reference."
    exit 1
fi

if [[ ! "$FRONTEND_IMAGE" =~ ^chandima0925/cropqueue-frontend@sha256:[a-f0-9]{64}$ ]]; then
    echo "Invalid frontend image reference."
    exit 1
fi

if [[ ! -f "$CURRENT" ]]; then
    echo "Current release metadata is missing."
    exit 1
fi

CANDIDATE=$(mktemp "$DEPLOY_DIR/.candidate.XXXXXX")

trap 'rm -f -- "$CANDIDATE"' EXIT

printf 'BACKEND_IMAGE=%s\nFRONTEND_IMAGE=%s\n' \
    "$BACKEND_IMAGE" \
    "$FRONTEND_IMAGE" > "$CANDIDATE"

if cmp -s "$CURRENT" "$CANDIDATE"; then
    echo "Requested release is already selected."
    exit 0
fi

unset BACKEND_IMAGE FRONTEND_IMAGE

compose() {
    local release_file="$1"
    shift

    docker compose \
        --env-file .env.deploy \
        --env-file "$release_file" \
        "$@"
}

echo "Checking current application health..."

bash "$DEPLOY_DIR/cd/healthcheck.sh"

echo "Pulling candidate images..."

compose "$CANDIDATE" pull backend frontend

echo "Deploying candidate release..."

if compose "$CANDIDATE" up -d \
    --no-deps \
    --force-recreate \
    --pull never \
    backend frontend &&

    bash "$DEPLOY_DIR/cd/healthcheck.sh"
then
    mv -f "$CANDIDATE" "$CURRENT"

    echo "Deployment successful."
else
    echo "Deployment failed. Starting rollback."

    if compose "$CURRENT" up -d \
        --no-deps \
        --force-recreate \
        --pull never \
        backend frontend &&

        bash "$DEPLOY_DIR/cd/healthcheck.sh"
    then
        echo "Rollback successful."
    else
        echo "CRITICAL: Rollback failed."
    fi

    exit 1
fi
