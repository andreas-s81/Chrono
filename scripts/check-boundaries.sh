#!/bin/sh
# Architecture boundaries from spec/SPEC-foundation.md (Project Structure, Conventions, Boundaries).
# Each rule is listed in CONSTRAINTS.md with its reason.
#
# Rules B1 and B4 always block. Rules B2, B3 and B5-B20 warn until CONSTRAINTS_WARN_UNTIL (exported by
# the Makefile) and block from the day after. Run outside make, every rule blocks.
# B9-B20 come from the Non-Functional Requirements in spec/SPEC-foundation.md (CC, MN, AR rule ids). They read
# production code only (App/ and Sources/); tests spell their values out (MN7).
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
# string literals and `//` comments; the body prints a finding with `hit()`. Strings go first, so "http://"
# inside a string isn't taken for a comment. `sample()` is true inside a `#Preview { … }` block and in
# `ChronoDesign/Gallery/`, where NFR MN7 allows sample literals.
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
report B1 always "ChronoFeatures must not import GRDB, EventKit or Carbon" \
    "$($grep -rnE "${imports}(GRDB|EventKit|Carbon)([[:space:].]|\$)" "$features" || true)"

# B2. ChronoCore is the pure domain: no UI frameworks, no persistence, no system adapters.
report B2 new "ChronoCore must not import SwiftUI, AppKit, GRDB, EventKit or Carbon" \
    "$($grep -rnE "${imports}(SwiftUI|AppKit|GRDB|EventKit|Carbon)([[:space:].]|\$)" "$sources/ChronoCore" || true)"

# B3. The clock is injected: only SystemTimeSource reads it. `= .now` and `timeIntervalSinceNow` read it too.
report B3 new "read the clock through TimeSource, not Date.now, Date(), = .now or timeIntervalSinceNow" \
    "$(code_matches 'Date\.now|Date\(\)|=[[:space:]]*\.now\b|timeIntervalSinceNow' App "$sources" |
       $grep -v '/ChronoCore/Time/TimeSource.swift:' || true)"

# B21. The calendar is injected too: only the composition root (App/) and previews pick the user's calendar.
report B21 new "inject Calendar; Calendar.current only in App/ and #Preview" \
    "$(perl_scan 'hit() if !sample() && $code =~ /\bCalendar\.current\b/;' "$sources")"

# B4. Feature views and the app use ChronoDesign tokens, never raw colours. Blocks from the start:
# design-system criterion 8 needs `make lint` to fail on a hex literal in feature code.
report B4 always "use ChronoDesign tokens, not hex literals or Color(red:...) outside ChronoDesign" \
    "$(code_matches 'Color\((red|white|hue|hex):|Color\(\.sRGB|NSColor\((red|calibratedRed|srgbRed|white):|"#[0-9a-fA-F]{6}' "$features" App)"

# B5. Structured concurrency only. CONSTRAINTS.md exception E2 lets the quit snapshot's semaphore in
# App/AppDelegate.swift stand: AppKit runs no main-actor work while it waits to terminate.
report B5 new "no DispatchQueue or DispatchSemaphore in new code; use async/await or an actor" \
    "$(code_matches 'DispatchQueue|DispatchSemaphore' App "$sources" | $grep -v '^App/AppDelegate.swift:.*DispatchSemaphore' || true)"

# B6, B7. Escape hatches carry their justification next to them.
report B6 new "@unchecked Sendable needs a comment explaining why it is safe" \
    "$(uncommented '@unchecked Sendable' App "$sources")"
report B7 new "try? is for best-effort reads only and needs a comment saying so" \
    "$(uncommented '(^|[^A-Za-z0-9_])try[?]' App "$sources")"

# B8. No singletons, and no network: the app is local-only, with no telemetry. CONSTRAINTS.md exception E1 lets
# exactly one file use URLSession: the public-holiday client. The path is matched whole, never by name.
network_client="$sources/ChronoSystem/NagerHolidayClient.swift"
report B8 new "no singletons (static shared or instance) and no network APIs (URLSession, Network)" \
    "$(code_matches "static (let|var) (shared|instance)\\b|${imports}Network\\b" App "$sources"
       code_matches "URLSession" App "$sources" | $grep -v "^$network_client:" || true)"

# B9 (CC5). No crash operators: postfix `!` force unwraps, `try!`, `as!`. `!=` and prefix `!` (negation) pass.
report B9 new "no force unwrap, try! or as! in production code; use guard, a typed error or a default" \
    "$(perl_scan 'hit() if $code =~ /[A-Za-z0-9_)\]]!(?!=)/;' App "$sources")"

# B10 (MN1). Layout numbers in feature views come from ChronoDesign tokens or a named `Layout` constant.
# Previews may use sample sizes (MN7).
report B10 new "no number other than 0 or 1 in .padding/.frame/.opacity/.cornerRadius/.animation/.font(.system(size:)); use a token or a named constant" \
    "$(perl_scan '
        while (!sample() && $code =~ /\.(?:padding|frame|opacity|cornerRadius|animation)\(([^)]*)|\.system\(size:\s*([^,)]*)/g) {
            my $args = defined $1 ? $1 : $2;
            if (grep { $_ !~ /^[01](?:\.0+)?$/ } ($args =~ /(?<![A-Za-z0-9_.])(\d+(?:\.\d+)?)(?![A-Za-z0-9_])/g)) { hit(); last }
        }' "$features" App)"

# B11 (MN3). Time arithmetic uses Duration and the injected Calendar, not seconds-per-hour or -day.
report B11 new "no 3600 or 86400 literals; use Duration helpers and the injected Calendar" \
    "$(perl_scan 'hit() if $code =~ /(?<![A-Za-z0-9_.])(3_?600|86_?400)(?![0-9_])/;' App "$sources")"

# B12 (MN4). Identifiers are typed constants, declared once, never literals at the call site. Previews and the
# gallery may use sample literals (MN7).
report B12 new "no string literal as an accessibility identifier, SF Symbol name, log subsystem or UserDefaults key; use a typed constant" \
    "$(perl_scan 'hit() if !sample() && $code =~ /accessibilityIdentifier\(\s*"|Image\(systemName:\s*"|systemImage:\s*"|Logger\(subsystem:\s*"|forKey:\s*"|UserDefaults\(suiteName:\s*"/;' App "$sources")"

# B13 (MN6). Formatting goes through FormatStyle or a named ChronoCore formatter.
report B13 new "no String(format:); use a FormatStyle or a named formatter" \
    "$(code_matches 'String\(format:' App "$sources")"

# B14 (AR2). View models import neither SwiftUI nor AppKit, so they test without rendering.
report B14 new "a *ViewModel.swift file must not import SwiftUI or AppKit" \
    "$(find App "$sources" -name '*ViewModel.swift' -exec $grep -nHE "${imports}(SwiftUI|AppKit)([[:space:].]|\$)" {} + || true)"

# B15 (AR4). Observation only.
report B15 new "use @Observable, not ObservableObject, @Published, @StateObject, @EnvironmentObject or Combine" \
    "$(code_matches "ObservableObject|@Published|@StateObject|@EnvironmentObject|${imports}Combine\\b" App "$sources")"

# B16 (AR7). Clocks tick through TimelineView.
report B16 new "no Timer.publish or Timer.scheduledTimer; use TimelineView" \
    "$(code_matches 'Timer\.(publish|scheduledTimer)' App "$sources")"

# B17 (AR8). Type erasure only at the shell's slot boundary.
report B17 new "AnyView only in ChronoFeatures/Shell and App; use some View and @ViewBuilder" \
    "$(code_matches '\bAnyView\b' "$sources" | $grep -v '/ChronoFeatures/Shell/' || true)"

# B18 (AR11). No global mutable state: a static var must be computed.
report B18 new "no stored static var; use static let or a computed property" \
    "$(perl_scan 'hit() if $code =~ /\bstatic\s+var\s+\w+\s*(?::[^={]*)?=/;' App "$sources")"

# B19 (CC2). A file is at most 400 lines.
report B19 new "a Swift file is at most 400 lines; split it by responsibility" \
    "$(find App "$sources" -name '*.swift' -exec wc -l {} + | awk '$2 != "total" && $1 > 400 { print $2 ": " $1 " lines" }')"

# B20 (CC2). A function, initializer, subscript or computed property is at most 40 lines, a SwiftUI body at most 50. Counted from the
# declaration line to its closing brace, after strings and comments are stripped.
report B20 new "a function, initializer or computed property is at most 40 lines (a body 50); extract subviews or helpers" \
    "$(find App "$sources" -name '*.swift' | sort | xargs /usr/bin/perl -ne '
        my $code = $_;
        $code =~ s/"(?:\\.|[^"\\])*"/""/g;
        $code =~ s{//.*$}{};
        if (!$depth && !$pending && $code =~ /^\s*(?:@\w+(?:\([^)]*\))?\s+)*(?:(?:public|private|fileprivate|internal|open|static|class|override|mutating|nonisolated|final)\s+)*(?:func\s+(\w+)|var\s+(\w+)\s*:[^=]*\{\s*$|(init|deinit|subscript)\b)/) {
            ($name, $start, $pending) = (defined $1 ? $1 : defined $2 ? $2 : $3, $., 1);
        } elsif ($pending && !$depth && $code =~ /^\s*(?:func|var|let|case|init|\})\b/) {
            $pending = 0;  # a requirement without a body (protocols)
        }
        if ($pending) {
            my $opens = () = $code =~ /\{/g;
            my $closes = () = $code =~ /\}/g;
            $depth += $opens - $closes;
            $opened ||= $opens > 0;
            if ($opened && $depth <= 0) {
                my $lines = $. - $start + 1;
                my $limit = $name eq "body" ? 50 : 40;
                print "$ARGV:$start: $name is $lines lines\n" if $lines > $limit;
                ($pending, $depth, $opened) = (0, 0, 0);
            }
        }
        if (eof) { close ARGV; ($pending, $depth, $opened) = (0, 0, 0) }' 2>/dev/null || true)"

# B22 (AR2, foundation resolved decision 9). A view model holds identifiers and domain values; its views turn them into
# design values. So a view-model file, extensions (`*ViewModel+*.swift`) included, imports no SwiftUI, AppKit or
# ChronoDesign.
report B22 new "a view-model file must not import SwiftUI, AppKit or ChronoDesign; pass design data in from App/" \
    "$(find App "$sources" \( -name '*ViewModel.swift' -o -name '*ViewModel+*.swift' \) \
        -exec $grep -nHE "${imports}(SwiftUI|AppKit|ChronoDesign)([[:space:].]|\$)" {} + || true)"

if [ "$blocked" -ne 0 ]; then
    exit 1
fi
if [ "$warned" -ne 0 ]; then
    echo "Boundary check passed with warnings."
else
    echo "Boundary check passed: rules B1-B22 hold."
fi
