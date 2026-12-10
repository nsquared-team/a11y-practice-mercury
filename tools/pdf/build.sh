#!/usr/bin/env bash
# Regenerates the PDF test files in public/. Needs Docker and Node.
set -euo pipefail
cd "$(dirname "$0")/../.."

docker build -q -t mercury-pdf-tools tools/pdf > /dev/null
node tools/pdf/export-data.mjs |
  docker run --rm -i -v "$PWD:/repo" mercury-pdf-tools python /repo/tools/pdf/build_pdfs.py
