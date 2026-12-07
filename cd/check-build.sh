#!/usr/bin/env bash

set -euo pipefail

if [[ $# -ne 2 ]]; then
    echo "Usage: check-build.sh CURRENT_BUILD NEW_BUILD"
    exit 1
fi

CURRENT_BUILD="$1"
NEW_BUILD="$2"

if [[ ! "$CURRENT_BUILD" =~ ^[1-9][0-9]{0,8}$ ]]; then
    echo "Invalid current build number."
    exit 1
fi

if [[ ! "$NEW_BUILD" =~ ^[1-9][0-9]{0,8}$ ]]; then
    echo "Invalid new build number."
    exit 1
fi

echo "Current build: $CURRENT_BUILD"
echo "Incoming build: $NEW_BUILD"

if (( NEW_BUILD <= CURRENT_BUILD )); then
    echo "Release rejected: old or duplicate build."
    exit 10
fi

echo "Release accepted: newer build detected."
exit 0
