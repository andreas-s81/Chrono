#!/bin/sh
# Prints line coverage for ChronoCore and ChronoData from the last `make test-unit` run
# (which passes --enable-code-coverage), and fails if either is below COVERAGE_MIN percent (default 80).
#
# SwiftPM builds one .xctest bundle per test target, and its own JSON export covers only one of them,
# so this merges every bundle with `llvm-cov export`.
set -eu
minimum="${COVERAGE_MIN:-80}"
pkg="Packages/ChronoKit"
products="$(dirname "$(swift test --package-path "$pkg" --show-codecov-path)")/.."
profile="$products/codecov/default.profdata"
if [ ! -f "$profile" ]; then
    echo "error: no coverage profile at $profile; run 'make test-unit' first." >&2
    exit 1
fi

set --
for bundle in "$products"/*Tests.xctest; do
    name=$(basename "$bundle" .xctest)
    if [ "$#" -eq 0 ]; then set -- "$bundle/Contents/MacOS/$name"; else set -- "$@" -object "$bundle/Contents/MacOS/$name"; fi
done

xcrun llvm-cov export -summary-only -instr-profile "$profile" "$@" \
    | /usr/bin/python3 -c '
import json, sys
sources, minimum = sys.argv[1], float(sys.argv[2])
files = json.load(sys.stdin)["data"][0]["files"]
failed = False
for target in ("ChronoCore", "ChronoData"):
    lines = [f["summary"]["lines"] for f in files if f["filename"].startswith(f"{sources}/{target}/")]
    count, covered = sum(l["count"] for l in lines), sum(l["covered"] for l in lines)
    if count == 0:
        print(f"{target}: no executable lines yet")
        continue
    percent = 100 * covered / count
    ok = percent >= minimum
    failed |= not ok
    print(f"{target}: {percent:.1f}% lines ({covered}/{count})" + ("" if ok else f"  BELOW {minimum:g}%"))
if failed:
    print(f"error: line coverage below {minimum:g}%", file=sys.stderr)
    sys.exit(1)
' "$(cd "$pkg" && pwd)/Sources" "$minimum"
