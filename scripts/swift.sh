#!/bin/sh
# Rulează Swift Package Manager; folosește Docker dacă nu există swift local.
cd "$(dirname "$0")/../Packages/VatraKit" || exit 1
if command -v swift >/dev/null 2>&1; then exec swift "$@"; fi
exec docker run --rm --network none -v "$PWD":/w -w /w swift:6.2-noble swift "$@"
