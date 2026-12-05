#!/bin/sh
# Line coverage from the last `make test-unit` run (which passes --enable-code-coverage).
# Thresholds and their reasons live in CONSTRAINTS.md:
#   - Gate: ChronoCore and ChronoData below COVERAGE_MIN (80) fails. Always blocks.
#   - Target: ChronoCore and ChronoData below RATCHET_MIN (95) warns until CONSTRAINTS_WARN_UNTIL
#     (exported by the Makefile) and fails after it. Run outside make, it fails straight away.
#   - Measured only: ChronoFeatures, ChronoDesign and ChronoSystem are printed, never gated.
#
# SwiftPM builds one .xctest bundle per test target, and its own JSON export covers only one of them,
# so this merges every bundle with `llvm-cov export`.
set -eu
minimum="${COVERAGE_MIN:-80}"
ratchet="${RATCHET_MIN:-95}"
warn_until="${CONSTRAINTS_WARN_UNTIL:-0000-00-00}"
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
import datetime, json, sys
sources, minimum, ratchet, warn_until = sys.argv[1], float(sys.argv[2]), float(sys.argv[3]), sys.argv[4]
files = json.load(sys.stdin)["data"][0]["files"]
warning_only = datetime.date.today().isoformat() <= warn_until
failed = False

def percent(target):
    lines = [f["summary"]["lines"] for f in files if f["filename"].startswith(f"{sources}/{target}/")]
    count, covered = sum(l["count"] for l in lines), sum(l["covered"] for l in lines)
    return (None if count == 0 else 100 * covered / count), covered, count

for target in ("ChronoCore", "ChronoData"):
    value, covered, count = percent(target)
    if value is None:
        print(f"{target}: no executable lines yet")
        continue
    note = ""
    if value < minimum:
        failed, note = True, f"  BELOW GATE {minimum:g}%"
    elif value < ratchet:
        if warning_only:
            note = f"  warning: below target {ratchet:g}% (blocks after {warn_until})"
        else:
            failed, note = True, f"  BELOW TARGET {ratchet:g}%"
    print(f"{target}: {value:.1f}% lines ({covered}/{count}){note}")

for target in ("ChronoFeatures", "ChronoDesign", "ChronoSystem"):
    value, covered, count = percent(target)
    shown = "no executable lines yet" if value is None else f"{value:.1f}% lines ({covered}/{count})"
    print(f"{target}: {shown}  (measured only)")

if failed:
    print("error: line coverage below the bar in CONSTRAINTS.md", file=sys.stderr)
    sys.exit(1)
' "$(cd "$pkg" && pwd)/Sources" "$minimum" "$ratchet" "$warn_until"
