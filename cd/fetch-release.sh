#!/usr/bin/env bash

set -euo pipefail
umask 077

CD_DIR=$(cd "$(dirname "$0")" && pwd)

RELEASE_IMAGE="chandima0925/cropqueue-release:current"

PUBLIC_KEY="/opt/cropqueue/cd/release-public.pem"

test -s "$PUBLIC_KEY" || {
    echo "Release verification key is missing." >&2
    exit 1
}

WORK=$(mktemp -d)
CID=""

cleanup() {
    if [[ -n "$CID" ]]; then
        docker rm -v "$CID" > /dev/null 2>&1 || true
    fi

    rm -rf -- "$WORK"
}

trap cleanup EXIT

echo "Fetching current release..." >&2

docker pull "$RELEASE_IMAGE" >&2

IMAGE_ID=$(docker image inspect \
    --format '{{.Id}}' "$RELEASE_IMAGE")

CID=$(docker create \
    --pull never \
    --network none \
    --entrypoint /not-executed \
    "$IMAGE_ID")

for FILE in release.txt release.sig
do
    docker cp "$CID:/$FILE" - |
        python3 -c '
import io
import sys
import tarfile

raw = sys.stdin.buffer.read(65537)
if len(raw) > 65536:
    raise SystemExit("Archive too large")

with tarfile.open(fileobj=io.BytesIO(raw)) as archive:
    members = archive.getmembers()
    if len(members) != 1:
        raise SystemExit("Invalid archive")

    item = members[0]
    if not item.isfile() or not 0 < item.size <= 8192:
        raise SystemExit("Invalid release file")

    sys.stdout.buffer.write(archive.extractfile(item).read())
' > "$WORK/$FILE"
done

echo "Verifying release signature..." >&2

bash "$CD_DIR/release.sh" verify \
    "$WORK" "$PUBLIC_KEY" >&2

cat "$WORK/release.txt"
