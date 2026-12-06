#!/bin/sh
# Line coverage from the last `make test-unit` run (which passes --enable-code-coverage).
# The one gate (CONSTRAINTS.md): ChronoCore and ChronoData below COVERAGE_MIN (80) fails. Each *ViewModel.swift
# file and the other targets are printed, never gated.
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
    print(f"{target}: {value:.1f}% lines ({covered}/{count}){note}")

for f in sorted(files, key=lambda f: f["filename"]):
    name = f["filename"]
    if not (name.startswith(f"{sources}/") and name.endswith("ViewModel.swift")):
        continue
    lines = f["summary"]["lines"]
    value = 100 * lines["covered"] / lines["count"] if lines["count"] else 100.0
    covered, count = lines["covered"], lines["count"]
    print(f"{name[len(sources) + 1:]}: {value:.1f}% lines ({covered}/{count})  (measured only)")

for target in ("ChronoFeatures", "ChronoDesign", "ChronoSystem"):
    value, covered, count = percent(target)
    shown = "no executable lines yet" if value is None else f"{value:.1f}% lines ({covered}/{count})"
    print(f"{target}: {shown}  (measured only)")

if failed:
    print("error: line coverage below the bar in CONSTRAINTS.md", file=sys.stderr)
    sys.exit(1)
' "$(cd "$pkg" && pwd)/Sources" "$minimum"
