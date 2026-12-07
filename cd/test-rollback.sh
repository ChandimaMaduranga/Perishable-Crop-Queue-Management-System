#!/usr/bin/env bash

set -euo pipefail
umask 077

CD_DIR="/opt/cropqueue/cd"

AVAILABLE=$(awk '/MemAvailable:/ {print $2}' /proc/meminfo)

if (( AVAILABLE < 750000 )); then
    echo "Insufficient memory for isolated test."
    exit 1
fi

WORK=$(mktemp -d)
export COMPOSE_PROJECT_NAME="cqrollback$(openssl rand -hex 6)"

unset BACKEND_IMAGE FRONTEND_IMAGE

compose() {
    local release="$1"
    shift

    docker compose \
      --project-directory "$WORK" \
      --env-file "$WORK/.env.deploy" \
      --env-file "$release" \
      -f "$WORK/docker-compose.yml" \
      "$@"
}

cleanup() {
    if [[ -f "$WORK/docker-compose.yml" ]]; then
        if ! compose "$WORK/baseline.env" down; then
            echo "Cleanup failed. Test files retained: $WORK"
            exit 1
        fi
    fi

    rm -rf -- "$WORK"
}

trap cleanup EXIT

echo "Checking original application..."
bash "$CD_DIR/healthcheck.sh"

cp /opt/cropqueue/.release.env "$WORK/baseline.env"
cp "$WORK/baseline.env" "$WORK/.release.env"

touch "$WORK/.env.deploy"
mkdir "$WORK/cd"

get_digest() {
    local repo="chandima0925/cropqueue-$1"
    local output digest

    output=$(docker pull "$repo:ci-14")
    printf '%s\n' "$output" >&2

    digest=$(printf '%s\n' "$output" |
        awk '/^Digest: / {print $2}')

    [[ "$digest" =~ ^sha256:[a-f0-9]{64}$ ]]

    printf '%s@%s\n' "$repo" "$digest"
}

BACKEND=$(get_digest backend)
FRONTEND=$(get_digest frontend)

printf 'BACKEND_IMAGE=%s\nFRONTEND_IMAGE=%s\n' \
    "$BACKEND" "$FRONTEND" > "$WORK/candidate.env"

if cmp -s "$WORK/baseline.env" "$WORK/candidate.env"; then
    echo "Both releases use identical image references."
    echo "A different test release is required."
    exit 1
fi

cat > "$WORK/docker-compose.yml" <<'YAML'
services:
  backend:
    image: "${BACKEND_IMAGE:?}"
    mem_limit: 128m
    cpus: 0.5
    entrypoint: ["node", "-e"]
    command:
      - >-
        require('http').createServer((req,res)=>{
        res.setHeader('Content-Type','application/json');
        res.end(JSON.stringify({success:true,status:'OK',data:{}}));
        }).listen(5000,'0.0.0.0')

  frontend:
    image: "${FRONTEND_IMAGE:?}"
    mem_limit: 96m
    cpus: 0.5
    depends_on:
      - backend
    ports:
      - "127.0.0.1:18082:80"
YAML

sed "s|/opt/cropqueue|$WORK|g" \
    "$CD_DIR/deploy.sh" > "$WORK/cd/deploy.sh"

sed 's|127.0.0.1:8081|127.0.0.1:18082|g' \
    "$CD_DIR/healthcheck.sh" > "$WORK/cd/real-healthcheck.sh"

cat > "$WORK/cd/healthcheck.sh" <<'CHECK'
#!/usr/bin/env bash
set -euo pipefail

DIR=$(cd "$(dirname "$0")" && pwd)

if [[ -f "$DIR/failure-test" ]]; then
    COUNT=$(cat "$DIR/failure-test")
    COUNT=$((COUNT + 1))
    printf '%s\n' "$COUNT" > "$DIR/failure-test"

    if (( COUNT == 2 )); then
        echo "Intentional test health check failure."
        exit 1
    fi
fi

bash "$DIR/real-healthcheck.sh"
CHECK

verify_images() {
    local component cid expected actual

    for component in backend frontend
    do
        expected=$(sed -n \
          "s/^${component^^}_IMAGE=//p" "$WORK/.release.env")

        cid=$(compose "$WORK/.release.env" ps -q "$component")

        actual=$(docker inspect \
          --format '{{.Config.Image}}' "$cid")

        test "$expected" = "$actual"
    done
}

echo "Starting isolated baseline..."

compose "$WORK/.release.env" up -d --pull never

bash "$WORK/cd/healthcheck.sh"
verify_images

echo "TEST 1: Successful image deployment"

bash "$WORK/cd/deploy.sh" "$BACKEND" "$FRONTEND"

cmp "$WORK/.release.env" "$WORK/candidate.env"
verify_images

echo "PASS: Successful deployment"

echo "TEST 2: Automatic rollback"

BASE_BACKEND=$(sed -n 's/^BACKEND_IMAGE=//p' "$WORK/baseline.env")
BASE_FRONTEND=$(sed -n 's/^FRONTEND_IMAGE=//p' "$WORK/baseline.env")

printf '0\n' > "$WORK/cd/failure-test"

if bash "$WORK/cd/deploy.sh" "$BASE_BACKEND" "$BASE_FRONTEND"; then
    echo "FAIL: Expected deployment failure."
    exit 1
fi

test "$(cat "$WORK/cd/failure-test")" -eq 3

cmp "$WORK/.release.env" "$WORK/candidate.env"
verify_images

bash "$WORK/cd/real-healthcheck.sh"

echo "PASS: Automatic rollback"

echo "Checking original application..."
bash "$CD_DIR/healthcheck.sh"

echo "All Docker deployment and rollback tests PASSED."
