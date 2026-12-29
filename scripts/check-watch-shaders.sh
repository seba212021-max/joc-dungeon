#!/bin/bash
# Compilează shaderele ceasului într-un browser (WebGL) și compară imaginile cu cele calculate de perechea lor în Swift. Cere Node cu Playwright.
set -euo pipefail
cd "$(dirname "$0")/.."
D=out/shadere-ceas; scripts/swift.sh run -c release vatra-tool shadere "$D"
[ -d "$D" ] || D="Packages/VatraKit/$D"
node scripts/check-watch-shaders.mjs "$D"
