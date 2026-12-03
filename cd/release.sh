#!/usr/bin/env bash

set -euo pipefail
umask 077

validate_release() {
    local build="$1"
    local commit="$2"
    local backend="$3"
    local frontend="$4"

    [[ "$build" =~ ^[1-9][0-9]{0,8}$ ]] || return 1

    [[ "$commit" =~ ^[a-f0-9]{40}$ ]] || return 1

    [[ "$backend" =~ ^chandima0925/cropqueue-backend@sha256:[a-f0-9]{64}$ ]] || return 1

    [[ "$frontend" =~ ^chandima0925/cropqueue-frontend@sha256:[a-f0-9]{64}$ ]] || return 1
}

case "${1:-}" in

    create)
        [[ $# -eq 7 ]] || exit 1

        output="$2"
        private_key="$3"
        build="$4"
        commit="$5"
        backend="$6"
        frontend="$7"

        validate_release \
            "$build" "$commit" "$backend" "$frontend"

        mkdir -p "$output"

        printf 'format=1\nproject=CropQueue\nbuild=%s\ncommit=%s\nbackend=%s\nfrontend=%s\n' \
            "$build" "$commit" "$backend" "$frontend" \
            > "$output/release.txt"

        openssl dgst -sha256 \
            -sign "$private_key" \
            -out "$output/release.sig" \
            "$output/release.txt"

        echo "Signed release created successfully."
        ;;

    verify)
        [[ $# -eq 3 ]] || exit 1

        output="$2"
        public_key="$3"

        openssl dgst -sha256 \
            -verify "$public_key" \
            -signature "$output/release.sig" \
            "$output/release.txt"

        mapfile -t lines < "$output/release.txt"

        [[ ${#lines[@]} -eq 6 ]] || exit 1

        [[ "${lines[0]}" == "format=1" ]] || exit 1
        [[ "${lines[1]}" == "project=CropQueue" ]] || exit 1
        [[ "${lines[2]}" == build=* ]] || exit 1
        [[ "${lines[3]}" == commit=* ]] || exit 1
        [[ "${lines[4]}" == backend=* ]] || exit 1
        [[ "${lines[5]}" == frontend=* ]] || exit 1

        validate_release \
            "${lines[2]#build=}" \
            "${lines[3]#commit=}" \
            "${lines[4]#backend=}" \
            "${lines[5]#frontend=}"

        echo "Release metadata validated successfully."
        ;;

    *)
        echo "Usage: release.sh create|verify ..."
        exit 1
        ;;

esac
