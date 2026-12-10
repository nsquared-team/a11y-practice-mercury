#!/usr/bin/env bash
# Checks the PDF test files in public/ against what docs/PDF-TEST-FILES.md says.
# Run build.sh first. Needs Docker.
set -uo pipefail
cd "$(dirname "$0")/../.."

docker run --rm -v "$PWD:/repo:ro" -e PYTHONDONTWRITEBYTECODE=1 mercury-pdf-tools \
  python /repo/tools/pdf/check_pdfs.py || status=1

for dir in public/accessible/reports public/reports; do
  echo "veraPDF (PDF/UA-1), $dir/weekly-extraction-summary.pdf:"
  # veraPDF exits nonzero when a file fails, which the broken one is meant to do.
  (docker run --rm -v "$PWD/$dir:/data:ro" verapdf/cli:latest \
    -f ua1 --format json /data/weekly-extraction-summary.pdf || true) |
    docker run --rm -i -e DIR="$dir" mercury-pdf-tools python -c '
import json, os, sys
d = json.load(sys.stdin)["report"]["jobs"][0]["validationResult"][0]["details"]
print("  rules: %(passedRules)s passed, %(failedRules)s failed; checks: %(passedChecks)s passed, %(failedChecks)s failed" % d)
for r in d.get("ruleSummaries", []):
    print("  %sx %s-%s %s" % (r["failedChecks"], r["clause"], r["testNumber"], r["description"]))
if "accessible" in os.environ["DIR"] and d["failedRules"]:
    sys.exit("  FAIL: the accessible file must have no failures")
' || status=1
done
exit "${status:-0}"
