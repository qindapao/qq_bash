#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

if ! command -v npx >/dev/null 2>&1 ; then
    echo "npx is required to build and serve the Pagefind search index" >&2
    exit 1
fi

bash build.sh
npx --yes pagefind@1.6.0 --site . --serve
