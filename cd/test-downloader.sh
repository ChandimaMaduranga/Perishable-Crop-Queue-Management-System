#!/usr/bin/env bash

set -euo pipefail
umask 077

CD_DIR="/opt/cropqueue/cd"
PACKAGE="/opt/cropqueue/cd-verification-test"

WORK=$(mktemp -d)
IMAGE="cropqueue-release-local-test:${WORK##*/}"

cleanup() {
    docker image rm "$IMAGE" >/dev/null 2>&1 || true
    rm -rf -- "$WORK"
}

trap cleanup EXIT

mkdir "$WORK/context"

cp "$PACKAGE/release.txt" "$WORK/context/"
cp "$PACKAGE/release.sig" "$WORK/context/"

cat > "$WORK/context/Dockerfile" <<'DOCKERFILE'
FROM scratch
COPY release.txt /release.txt
COPY release.sig /release.sig
DOCKERFILE

echo "Building temporary release image..."

docker build --network none \
    -t "$IMAGE" "$WORK/context"

cp "$CD_DIR/release.sh" "$WORK/"

python3 - "$CD_DIR" "$WORK" "$IMAGE" <<'PY'
from pathlib import Path
import sys

source = Path(sys.argv[1]) / "fetch-release.sh"
target = Path(sys.argv[2]) / "fetch-release.sh"
image = sys.argv[3]

text = source.read_text()

changes = [
    (
        'RELEASE_IMAGE="chandima0925/cropqueue-release:current"',
        f'RELEASE_IMAGE="{image}"'
    ),
    (
        'docker pull "$RELEASE_IMAGE" >&2',
        'docker image inspect "$RELEASE_IMAGE" >/dev/null'
    )
]

for old, new in changes:
    assert text.count(old) == 1
    text = text.replace(old, new, 1)

target.write_text(text)
PY

echo "Testing release extraction and verification..."

bash "$WORK/fetch-release.sh" > "$WORK/result.txt"

cmp "$PACKAGE/release.txt" "$WORK/result.txt"

echo "Release metadata matches original."
echo "Local release downloader test PASSED."
