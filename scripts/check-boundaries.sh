#!/bin/sh
# Enforces the target dependency rule (spec/SPEC-foundation.md, Project Structure):
# ChronoFeatures talks to ChronoCore protocols only, never to GRDB, EventKit or Carbon.
set -eu
dir="Packages/ChronoKit/Sources/ChronoFeatures"
violations=$(grep -rnE '^[[:space:]]*(@[A-Za-z_]+[[:space:]]+)*import[[:space:]]+(GRDB|EventKit|Carbon)([[:space:].]|$)' "$dir" || true)
if [ -n "$violations" ]; then
    echo "error: ChronoFeatures must not import GRDB, EventKit or Carbon:" >&2
    echo "$violations" >&2
    exit 1
fi
echo "Boundary check passed: ChronoFeatures imports no GRDB, EventKit or Carbon."
