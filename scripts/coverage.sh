#!/bin/sh
# Prints line coverage for ChronoCore and ChronoData from the last `make test-unit` run
# (which passes --enable-code-coverage). Reads the JSON export SwiftPM writes.
set -eu
pkg="Packages/ChronoKit"
json=$(swift test --package-path "$pkg" --show-codecov-path)
if [ ! -f "$json" ]; then
    echo "error: no coverage data at $json; run 'make test-unit' first." >&2
    exit 1
fi
/usr/bin/python3 - "$json" "$(cd "$pkg" && pwd)/Sources" <<'PY'
import json, sys
data, sources = json.load(open(sys.argv[1])), sys.argv[2]
for target in ("ChronoCore", "ChronoData"):
    prefix = f"{sources}/{target}/"
    lines = [f["summary"]["lines"] for f in data["data"][0]["files"] if f["filename"].startswith(prefix)]
    count, covered = sum(l["count"] for l in lines), sum(l["covered"] for l in lines)
    if count == 0:
        print(f"{target}: no executable lines yet")
    else:
        print(f"{target}: {100 * covered / count:.1f}% lines ({covered}/{count})")
PY
