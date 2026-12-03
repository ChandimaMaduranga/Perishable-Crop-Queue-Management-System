#!/usr/bin/env bash

set -euo pipefail
umask 077

cd /opt/cropqueue

if [[ -f .release.env ]]; then
    echo "Release metadata already exists."
    exit 0
fi

get_digest() {
    local component="$1"
    local repository="chandima0925/cropqueue-$component"
    local image_id
    local digest

    image_id=$(docker inspect \
        --type container \
        --format '{{.Image}}' \
        "cropqueue-$component")

    digest=$(docker image inspect \
        --format '{{range .RepoDigests}}{{println .}}{{end}}' \
        "$image_id" |
        grep -E "^${repository}@sha256:[a-f0-9]{64}$")

    test "$(docker image inspect \
        --format '{{.Id}}' "$digest")" = "$image_id"

    printf '%s\n' "$digest"
}

BACKEND=$(get_digest backend)
FRONTEND=$(get_digest frontend)

TEMP=$(mktemp .release.XXXXXX)
trap 'rm -f -- "$TEMP"' EXIT

printf 'BACKEND_IMAGE=%s\nFRONTEND_IMAGE=%s\n' \
    "$BACKEND" "$FRONTEND" > "$TEMP"

mv "$TEMP" .release.env

echo "Current release initialized successfully."
