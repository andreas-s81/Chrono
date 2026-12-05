#!/bin/sh
# Architecture boundaries from spec/SPEC-foundation.md (Project Structure, Conventions, Boundaries).
# Each rule is listed in CONSTRAINTS.md with its reason.
#
# Rules B1 and B4 always block. Rules B2, B3 and B5-B8 warn until CONSTRAINTS_WARN_UNTIL (exported by
# the Makefile) and block from the day after. Run outside make, every rule blocks.
set -eu
grep=/usr/bin/grep
sources="Packages/ChronoKit/Sources"
features="$sources/ChronoFeatures"
today=$(date +%Y-%m-%d)
warn_until="${CONSTRAINTS_WARN_UNTIL:-0000-00-00}"
blocked=0
warned=0

# report <id> <always|new> <message> <matches>
report() {
    [ -n "$4" ] || return 0
    if [ "$2" = always ] || [ "$today" \> "$warn_until" ]; then
        echo "error: [$1] $3" >&2
        blocked=1
    else
        echo "warning: [$1] $3 (blocks after $warn_until)" >&2
        warned=1
    fi
    echo "$4" | sed 's/^/  /' >&2
}

# code_matches <pattern> <paths...>: matching lines, minus comment-only lines (prose about an API).
code_matches() {
    pattern=$1
    shift
    $grep -rnE "$pattern" "$@" 2>/dev/null | $grep -vE '^[^:]+:[0-9]+:[[:space:]]*//' || true
}

# uncommented <pattern> <paths...>: matching lines with no `//` on the line or the two lines above.
uncommented() {
    pattern=$1
    shift
    find "$@" -name '*.swift' | sort | while read -r file; do
        awk -v pat="$pattern" -v f="$file" '
            $0 ~ pat && $0 !~ /^[[:space:]]*\/\// && $0 !~ /\/\// && p1 !~ /\/\// && p2 !~ /\/\// {
                print f ":" NR ":" $0
            }
            { p2 = p1; p1 = $0 }' "$file"
    done
}

imports='^[[:space:]]*(@[A-Za-z_]+[[:space:]]+)*import[[:space:]]+'

# B1. ChronoFeatures talks to ChronoCore protocols only, never GRDB, EventKit or Carbon.
report B1 always "ChronoFeatures must not import GRDB, EventKit or Carbon" \
    "$($grep -rnE "${imports}(GRDB|EventKit|Carbon)([[:space:].]|\$)" "$features" || true)"

# B2. ChronoCore is the pure domain: no UI frameworks, no persistence, no system adapters.
report B2 new "ChronoCore must not import SwiftUI, AppKit, GRDB, EventKit or Carbon" \
    "$($grep -rnE "${imports}(SwiftUI|AppKit|GRDB|EventKit|Carbon)([[:space:].]|\$)" "$sources/ChronoCore" || true)"

# B3. The clock is injected: only SystemTimeSource reads it.
report B3 new "read the clock through TimeSource, not Date.now or Date()" \
    "$(code_matches 'Date\.now|Date\(\)' App "$sources" | $grep -v '/ChronoCore/Time/TimeSource.swift:' || true)"

# B4. Feature views and the app use ChronoDesign tokens, never raw colours. Blocks from the start:
# design-system criterion 8 needs `make lint` to fail on a hex literal in feature code.
report B4 always "use ChronoDesign tokens, not hex literals or Color(red:...) outside ChronoDesign" \
    "$(code_matches 'Color\((red|white|hue|hex):|NSColor\((red|calibratedRed|srgbRed|white):|"#[0-9a-fA-F]{6}' "$features" App)"

# B5. Structured concurrency only.
report B5 new "no DispatchQueue in new code; use async/await or an actor" \
    "$(code_matches 'DispatchQueue' App "$sources")"

# B6, B7. Escape hatches carry their justification next to them.
report B6 new "@unchecked Sendable needs a comment explaining why it is safe" \
    "$(uncommented '@unchecked Sendable' App "$sources")"
report B7 new "try? is for best-effort reads only and needs a comment saying so" \
    "$(uncommented '(^|[^A-Za-z0-9_])try[?]' App "$sources")"

# B8. No singletons, and no network: the app is local-only, with no telemetry.
report B8 new "no singletons (static shared) and no network APIs (URLSession, Network)" \
    "$(code_matches "static (let|var) shared\\b|URLSession|${imports}Network\\b" App "$sources")"

if [ "$blocked" -ne 0 ]; then
    exit 1
fi
if [ "$warned" -ne 0 ]; then
    echo "Boundary check passed with warnings."
else
    echo "Boundary check passed: rules B1-B8 hold."
fi
