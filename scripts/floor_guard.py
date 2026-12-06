#!/usr/bin/env python3
"""Floor guard: diff-scoped check for moves that quietly lower the bar (see CONSTRAINTS.md "Floor").

Usage: python3 scripts/floor_guard.py [--base <ref>]
Default base: origin/main if it exists, else main. On main itself the merge base is HEAD, so the
guard checks uncommitted work (tracked and untracked).

Only added lines are checked. Exit codes: 0 clean, 1 at least one finding, 2 the guard could not run.
Findings name the rule and the location only, never the matched text (it may hold a secret).
"""

import re
import subprocess
import sys

CODE = re.compile(r"(\.swift|\.sh|\.ya?ml|Makefile)$")
TEST_FILE = re.compile(r"(^|/)(Tests|AppUITests)/.*\.swift$")

RULES = [
    # A silenced checker: formatter ignores, concurrency escape hatches, suppressed warnings.
    ("silenced-checker", CODE, re.compile(
        r"swift-format-ignore|swiftlint:disable|nonisolated\(unsafe\)|@preconcurrency"
        r"|SWIFT_SUPPRESS_WARNINGS|-suppress-warnings|unsafeFlags\(|-disable-actor-data-race-checks"
    )),
    # A stub that type-checks, an error swallowed whole, code compiled out.
    ("unfinished-work", re.compile(r"\.swift$"), re.compile(
        r"\b(fatalError|preconditionFailure)\(\s*(\)|\"[^\"]*(TODO|[Nn]ot implemented|[Uu]nimplemented))"
        r"|catch\s*(let\s+\w+\s*)?\{\s*\}|^\s*#if\s+(false|0)\b"
    )),
    # A test skipped or forced to pass. `.disabled(` is checked in test files only: in app code it is SwiftUI's.
    ("test-skipped", CODE, re.compile(r"XCTSkip|withKnownIssue|-skip-testing|--skip\b")),
    ("test-skipped", TEST_FILE, re.compile(r"\.disabled\(|\.enabled\(if:\s*false|\|\|\s*true\b|\btrue\s*\|\|")),
    # High-confidence secret shapes only. Chrono has no secrets by design.
    ("secret", re.compile(r".*"), re.compile(
        r"-----BEGIN [A-Z ]*PRIVATE KEY-----|\bAKIA[0-9A-Z]{16}\b|\bgh[pousr]_[A-Za-z0-9]{36}\b"
        r"|\bsk-[A-Za-z0-9_-]{20,}\b|\bxox[abprs]-[A-Za-z0-9-]{10,}"
        r"|(?i:(api[_-]?key|secret|password|passwd|token)\s*[:=]\s*\"[^\"\s]{12,}\")"
    )),
]

# Settings whose removal weakens the compiler's check: (file pattern, line pattern).
SETTINGS = [
    (r"Package\.swift$", r"treatAllWarnings\(as: \.error\)"),
    (r"Package\.swift$", r"swiftLanguageModes: \[\.v6\]"),
    (r"project\.yml$", r"(SWIFT|GCC)_TREAT_WARNINGS_AS_ERRORS: YES"),
    (r"project\.yml$", r"SWIFT_STRICT_CONCURRENCY: complete"),
    (r"project\.yml$", r"ENABLE_HARDENED_RUNTIME: YES"),
    (r"project\.yml$", r"--options=runtime"),
]
ENTITLEMENTS = re.compile(r"\.entitlements$")


def git(*args, diff_exit=False):
    """Return stdout, or None on failure. `git diff --no-index` exits 1 when the sides differ."""
    proc = subprocess.run(["git", *args], capture_output=True, text=True)
    if proc.returncode == 0 or (diff_exit and proc.returncode == 1):
        return proc.stdout
    return None


def bail(message):
    print(f"floor-guard: {message}", file=sys.stderr)
    sys.exit(2)


def collect(diff):
    """Split a unified diff into added and removed lines."""
    added, removed = [], []
    file, new_line, in_header = "", 0, False
    for line in diff.split("\n"):
        if line.startswith("diff "):
            in_header = True
        elif line.startswith("@@"):
            in_header = False
            m = re.match(r"^@@ -\d+(?:,\d+)? \+(\d+)", line)
            new_line = int(m[1]) if m else 0
        elif in_header:
            if line.startswith("--- "):
                file = re.sub(r"^a/", "", line[4:]).rstrip("\t")
            elif line.startswith("+++ ") and line[4:].rstrip("\t") != "/dev/null":
                file = re.sub(r"^b/", "", line[4:]).rstrip("\t")
        elif line.startswith("+"):
            added.append((file, new_line, line[1:]))
            new_line += 1
        elif line.startswith("-"):
            removed.append((file, line[1:]))
    return added, removed


def main():
    top = git("rev-parse", "--show-toplevel")
    if not top:
        bail("not inside a git work tree")
    base = sys.argv[sys.argv.index("--base") + 1] if "--base" in sys.argv[1:-1] else (
        "origin/main" if git("rev-parse", "--verify", "--quiet", "origin/main") else "main")
    merge_base = git("-C", top.strip(), "merge-base", base, "HEAD")
    if not merge_base:
        bail(f"no merge base against {base}")

    run = lambda *a, **k: git("-C", top.strip(), *a, **k)
    tracked = run("diff", "--src-prefix=a/", "--dst-prefix=b/", "--unified=0", merge_base.strip(), "--")
    untracked = run("ls-files", "--others", "--exclude-standard")
    if tracked is None or untracked is None:
        bail("could not diff the work tree")
    parts = [tracked]
    for f in filter(None, untracked.split("\n")):
        d = run("diff", "--src-prefix=a/", "--dst-prefix=b/", "--no-index", "--unified=0", "/dev/null", f,
                diff_exit=True)
        if d is None:
            bail(f"could not diff untracked file {f}")
        parts.append(d)
    added, removed = collect("\n".join(parts))

    findings = []
    for file, line, text in added:
        if file == "scripts/floor_guard.py":  # the guard names its patterns
            continue
        for rule, files, pattern in RULES:
            if files.search(file) and pattern.search(text):
                findings.append((rule, f"{file}:{line}"))
    for file_pattern, line_pattern in SETTINGS:
        fp, lp = re.compile(file_pattern), re.compile(line_pattern)
        kept = {t.strip() for f, _, t in added if fp.search(f) and lp.search(t)}
        for f, text in removed:
            if fp.search(f) and lp.search(text) and text.strip() not in kept:
                findings.append(("compiler-check-weakened", f"{f} ({line_pattern})"))
    for f in sorted({f for f, *_ in added} | {f for f, _ in removed}):
        if ENTITLEMENTS.search(f):
            findings.append(("entitlements-changed", f"{f} (spec: ask first)"))

    if not findings:
        print("floor-guard: clean")
        return 0
    print(f"floor-guard: {len(findings)} finding(s):", file=sys.stderr)
    for rule, where in findings:
        print(f"  [{rule}] {where}", file=sys.stderr)
    print("\nFix the code. If the finding is wrong, say so and change the rule in CONSTRAINTS.md.", file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
