#!/usr/bin/env bash

set -euo pipefail
umask 077

[[ $# -eq 4 ]] || exit 1

DOCKER_HOST_URI="$1"
DOCKER_CONFIG_DIR="$2"
SIGNING_KEY="$3"
BUILD="$4"

[[ "$BUILD" =~ ^[1-9][0-9]{0,8}$ ]] || exit 1

COMMIT=$(git rev-parse HEAD)

RELEASE_REPO="chandima0925/cropqueue-release"

docker_cli() {
    docker \
      --config "$DOCKER_CONFIG_DIR" \
      --host "$DOCKER_HOST_URI" \
      "$@"
}

get_digest() {
    local component="$1"
    local repo="chandima0925/cropqueue-$component"
    local digest

    digest=$(docker_cli image inspect \
      --format '{{range .RepoDigests}}{{println .}}{{end}}' \
      "$repo:ci-$BUILD" |
      grep -E "^${repo}@sha256:[a-f0-9]{64}$" |
      sort -u)

    [[ "$digest" =~ ^${repo}@sha256:[a-f0-9]{64}$ ]] || return 1

    printf '%s\n' "$digest"
}

BACKEND=$(get_digest backend)
FRONTEND=$(get_digest frontend)

TEMP_DIR=$(mktemp -d)

trap 'rm -rf -- "$TEMP_DIR"' EXIT

bash cd/release.sh create \
    "$TEMP_DIR" \
    "$SIGNING_KEY" \
    "$BUILD" \
    "$COMMIT" \
    "$BACKEND" \
    "$FRONTEND"

cat > "$TEMP_DIR/Dockerfile" <<'EOF'
FROM scratch
COPY release.txt /release.txt
COPY release.sig /release.sig
EOF

docker_cli build \
    -t "$RELEASE_REPO:ci-$BUILD" \
    "$TEMP_DIR"

docker_cli push "$RELEASE_REPO:ci-$BUILD"

docker_cli tag \
    "$RELEASE_REPO:ci-$BUILD" \
    "$RELEASE_REPO:current"

docker_cli push "$RELEASE_REPO:current"

echo "Signed release publishing completed."
