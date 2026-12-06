#!/bin/sh
# Architecture boundaries from spec/SPEC-foundation.md. Each rule is listed in CONSTRAINTS.md with its reason.
# Every rule blocks. They read production code only (App/ and Sources/).
set -eu
grep=/usr/bin/grep
sources="Packages/ChronoKit/Sources"
features="$sources/ChronoFeatures"
failed=0

# report <id> <message> <matches>
report() {
    [ -n "$3" ] || return 0
    echo "error: [$1] $2" >&2
    echo "$3" | sed 's/^/  /' >&2
    failed=1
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
        # A `//` inside a string literal ("http://…") is not a comment: strings are blanked before looking.
        awk -v pat="$pattern" -v f="$file" '
            { code = $0; gsub(/"([^"\\]|\\.)*"/, "\"\"", code) }
            code ~ pat && code !~ /\/\// && p1 !~ /\/\// && p2 !~ /\/\// {
                print f ":" NR ":" $0
            }
            { p2 = p1; p1 = code }' "$file"
    done
}

imports='^[[:space:]]*(@[A-Za-z_]+[[:space:]]+)*import[[:space:]]+'

# perl_scan <perl-body> <paths...>: runs the perl body once per Swift line with `$code` set to the line minus
# string literals and `//` comments; the body prints a finding with `hit()`. `sample()` is true inside a
# `#Preview { … }` block and in `ChronoDesign/Gallery/`, where sample values are fine.
perl_scan() {
    body=$1
    shift
    find "$@" -name '*.swift' | sort | xargs /usr/bin/perl -ne '
        BEGIN { our ($depth, $pending, $sample) = (0, 0, 0); sub hit { print "$ARGV:$.:$_" } sub sample { $main::sample } }
        our ($code, $depth, $pending, $sample);
        $code = $_;
        $code =~ s/"(?:\\.|[^"\\])*"/""/g;
        $code =~ s{//.*$}{};
        my $opens = () = $code =~ /\{/g;
        my $closes = () = $code =~ /\}/g;
        $pending = 1 if !$pending && $depth <= 0 && $code =~ /^\s*#Preview\b/;
        my $in = $pending || $depth > 0;
        if ($in) { $depth += $opens - $closes; $pending = 0 if $opens > 0; $depth = 0 if $depth < 0 }
        $sample = $in || $ARGV =~ m{/ChronoDesign/Gallery/};
        '"$body"'
        if (eof) { ($depth, $pending) = (0, 0); close ARGV }' 2>/dev/null || true
}

# B1. ChronoFeatures talks to ChronoCore protocols only, never GRDB, EventKit or Carbon.
report B1 "ChronoFeatures must not import GRDB, EventKit or Carbon" \
    "$($grep -rnE "${imports}(GRDB|EventKit|Carbon)([[:space:].]|\$)" "$features" || true)"

# B2. ChronoCore is the pure domain: no UI frameworks, no persistence, no system adapters.
report B2 "ChronoCore must not import SwiftUI, AppKit, GRDB, EventKit or Carbon" \
    "$($grep -rnE "${imports}(SwiftUI|AppKit|GRDB|EventKit|Carbon)([[:space:].]|\$)" "$sources/ChronoCore" || true)"

# B3. The clock is injected: only SystemTimeSource reads it. `= .now` and `timeIntervalSinceNow` read it too.
report B3 "read the clock through TimeSource, not Date.now, Date(), = .now or timeIntervalSinceNow" \
    "$(code_matches 'Date\.now|Date\(\)|=[[:space:]]*\.now\b|timeIntervalSinceNow' App "$sources" |
       $grep -v '/ChronoCore/Time/TimeSource.swift:' || true)"

# B21. The calendar is injected too: only the composition root (App/) and previews pick the user's calendar.
report B21 "inject Calendar; Calendar.current only in App/ and #Preview" \
    "$(perl_scan 'hit() if !sample() && $code =~ /\bCalendar\.current\b/;' "$sources")"

# B4. Feature views and the app use ChronoDesign tokens, never raw colours (design-system criterion 8).
report B4 "use ChronoDesign tokens, not hex literals or Color(red:...) outside ChronoDesign" \
    "$(code_matches 'Color\((red|white|hue|hex):|Color\(\.sRGB|NSColor\((red|calibratedRed|srgbRed|white):|"#[0-9a-fA-F]{6}' "$features" App)"

# B6. `@unchecked Sendable` switches off a compiler check, so it says why it is safe.
report B6 "@unchecked Sendable needs a comment explaining why it is safe" \
    "$(uncommented '@unchecked Sendable' App "$sources")"

# B8. No singletons, and no network: the app is local-only, with no telemetry. Only the public-holiday client
# may use URLSession (SPEC-schedule.md D16). The path is matched whole, never by name.
network_client="$sources/ChronoSystem/NagerHolidayClient.swift"
report B8 "no singletons (static shared or instance) and no network APIs (URLSession, Network)" \
    "$(code_matches "static (let|var) (shared|instance)\\b|${imports}Network\\b" App "$sources"
       code_matches "URLSession" App "$sources" | $grep -v "^$network_client:" || true)"

# B11. Time arithmetic uses Duration and the injected Calendar: a day is not always 86,400 s.
report B11 "no 3600 or 86400 literals; use Duration helpers and the injected Calendar" \
    "$(perl_scan 'hit() if $code =~ /(?<![A-Za-z0-9_.])(3_?600|86_?400)(?![0-9_])/;' App "$sources")"

# B22. A view model holds identifiers and domain values; its views turn them into design values. So a view-model
# file, extensions (`*ViewModel+*.swift`) included, imports no SwiftUI, AppKit or ChronoDesign.
report B22 "a view-model file must not import SwiftUI, AppKit or ChronoDesign; pass design data in from App/" \
    "$(find App "$sources" \( -name '*ViewModel.swift' -o -name '*ViewModel+*.swift' \) \
        -exec $grep -nHE "${imports}(SwiftUI|AppKit|ChronoDesign)([[:space:].]|\$)" {} + || true)"

if [ "$failed" -ne 0 ]; then
    exit 1
fi
echo "Boundary check passed."
