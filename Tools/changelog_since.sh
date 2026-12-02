#!/usr/bin/env bash
set -euo pipefail
if [ "$#" -ne 1 ]; then
    echo "Usage: $0 BASE_REVISION" >&2
    exit 2
fi
base="$(git rev-parse --verify --end-of-options "$1^{commit}")"
git merge-base --is-ancestor "$base" HEAD
git log --first-parent --reverse --format='- %s (%h)' "$base..HEAD"
