#!/usr/bin/env python3
"""Floor guard: diff-scoped enforcement of the CONSTRAINTS.md floor.

Usage: python3 scripts/floor_guard.py [--base <ref>]
Default base: origin/main if it exists, else main. On main itself the merge base is HEAD, so the
guard checks uncommitted work (tracked and untracked), which is what a pre-commit run needs.

Exit codes: 0 clean, 1 at least one floor violation, 2 the guard could not run. A 2 is never a 0.
Findings name the rule and the location only, never the matched text (it may hold a secret).

Swift port of the constraint-driven-development floor-guard reference. Same contract; the patterns
are Swift/Xcode/SwiftPM specific, and three Chrono-specific guards are added: compiler and
swift-format settings, the coverage numbers in scripts and the Makefile, and entitlements.
"""

import json
import os
import re
import subprocess
import sys

# --- git plumbing ------------------------------------------------------------------------------


def git(*args, diff_exit=False):
    """Return stdout, or None on failure. `git diff --no-index` exits 1 when the sides differ."""
    proc = subprocess.run(["git", *args], capture_output=True, text=True)
    if proc.returncode == 0 or (diff_exit and proc.returncode == 1):
        return proc.stdout
    return None


def bail(message):
    print(f"floor-guard: {message}", file=sys.stderr)
    sys.exit(2)


def parse_base(argv):
    if "--base" in argv:
        i = argv.index("--base")
        if i + 1 >= len(argv):
            bail("--base needs a ref")
        return argv[i + 1]
    return "origin/main" if git("rev-parse", "--verify", "--quiet", "origin/main") else "main"


# --- patterns ----------------------------------------------------------------------------------

CODE = re.compile(r"(\.swift|\.sh|\.py|\.ya?ml|Makefile)$")
TEST_FILE = re.compile(r"(^|/)(Tests|AppUITests)/.*\.swift$")
CONSTRAINTS = re.compile(r"(^|/)CONSTRAINTS\.md$")

# 1. A silenced checker: formatter ignores, concurrency escape hatches, suppressed warnings.
SUPPRESSIONS = re.compile(
    r"swift-format-ignore|swiftlint:disable|nonisolated\(unsafe\)|@preconcurrency"
    r"|SWIFT_SUPPRESS_WARNINGS|-suppress-warnings|unsafeFlags\(|-disable-actor-data-race-checks"
)
# 4. Unfinished work. A multi-line empty catch is not caught; this is deliberately regex-shallow.
STUBS = re.compile(
    r"\b(fatalError|preconditionFailure)\(\s*(\)|\"[^\"]*(TODO|[Nn]ot implemented|[Uu]nimplemented))"
    r"|catch\s*(let\s+\w+\s*)?\{\s*\}|\bTODO\b|\bFIXME\b"
)
# 2. A test made easier. The Swift Testing traits are checked in test files only: in app code,
# `.disabled(` is SwiftUI's modifier for a disabled control, not a skipped test.
TRAIT_SKIPS = re.compile(r"\.disabled\(|\.enabled\(if:\s*false")
SKIPS = re.compile(r"XCTSkip|withKnownIssue|-skip-testing|--skip\b")
# Code compiled out (`#if false`), and a condition forced true, as in `#expect(a == b || true)`. In the Makefile, a
# recipe line that can no longer fail.
COMPILED_OUT = re.compile(r"^\s*#if\s+(false|0)\b")
FORCED_TRUE = re.compile(r"\|\|\s*true\b|\btrue\s*\|\|")
# Parameterized tests run over every case of an enum (`StoreKind.allCases`): narrowing that drops a backend.
ALL_CASES = re.compile(r"\b\w+\.allCases\b")
# The scripts that enforce the floor. Any line removed from them may drop a check, so it is reported for a human
# to see; additions pass. `test-unit` is the recipe whose run the coverage and floor numbers come from.
GUARD_SCRIPTS = re.compile(r"^scripts/(check-boundaries\.sh|coverage\.sh|floor_guard\.py)$")
GUARDED_RECIPES = ("test-unit",)
ASSERTION = re.compile(r"#expect\b|#require\b|XCTAssert\w*\(|XCTFail\(|XCTUnwrap\(")
TEST_DECL = re.compile(r"@Test\b|func test\w*\(")
# Secrets. gitleaks is the de facto tool but was not adopted (no new Homebrew tools without asking,
# see CONSTRAINTS.md); this covers the high-confidence shapes only.
SECRETS = re.compile(
    r"-----BEGIN [A-Z ]*PRIVATE KEY-----|\bAKIA[0-9A-Z]{16}\b|\bgh[pousr]_[A-Za-z0-9]{36}\b"
    r"|\bsk-[A-Za-z0-9_-]{20,}\b|\bxox[abprs]-[A-Za-z0-9-]{10,}"
    r"|(?i:(api[_-]?key|secret|password|passwd|token)\s*[:=]\s*\"[^\"\s]{12,}\")"
)

# 1b. Thresholds outside CONSTRAINTS.md. Each guarded setting: (file pattern, line pattern, kind).
# kind "min": the captured number going down loosens. "max": going up loosens. "flag": removing the
# line loosens. "date": a later captured date loosens; removing the line tightens (silent).
GUARDED = [
    (r"Package\.swift$", r"treatAllWarnings\(as: \.error\)", "flag"),
    (r"Package\.swift$", r"swiftLanguageModes: \[\.v6\]", "flag"),
    (r"project\.yml$", r"(SWIFT|GCC)_TREAT_WARNINGS_AS_ERRORS: YES", "flag"),
    (r"project\.yml$", r"SWIFT_STRICT_CONCURRENCY: complete", "flag"),
    (r"project\.yml$", r"ENABLE_HARDENED_RUNTIME: YES", "flag"),
    (r"project\.yml$", r"--options=runtime", "flag"),
    (r"Makefile$", r"--strict", "flag"),
    (r"Makefile$", r"scripts/(check-boundaries|coverage)\.sh|scripts/floor_guard\.py", "flag"),
    (r"coverage\.sh$", r"COVERAGE_MIN:-(\d+(?:\.\d+)?)", "min"),
    (r"coverage\.sh$", r"RATCHET_MIN:-(\d+(?:\.\d+)?)", "min"),
    (r"coverage\.sh$", r"VIEWMODEL_MIN:-(\d+(?:\.\d+)?)", "min"),
    (r"Makefile$", r"CONSTRAINTS_WARN_UNTIL\s*:?=\s*(\d{4}-\d{2}-\d{2})", "date"),
]
SWIFT_FORMAT = re.compile(r"(^|/)\.swift-format$")
ENTITLEMENTS = re.compile(r"\.entitlements$")


# --- diff walk ---------------------------------------------------------------------------------


def collect(diff):
    """Split a unified diff into added lines, removed lines and deleted files."""
    added, removed, deleted = [], [], []
    path = lambda s: re.sub(r"^[ab]/", "", s).rstrip("\t")
    file = old_file = ""
    in_header = False
    old_line = new_line = 0
    for line in diff.split("\n"):
        if line.startswith("diff "):
            in_header = True
        elif line.startswith("@@"):
            in_header = False
            m = re.match(r"^@@ -(\d+)(?:,\d+)? \+(\d+)", line)
            if m:
                old_line, new_line = int(m[1]), int(m[2])
        elif in_header:
            if line.startswith("--- "):
                old_file = path(line[4:])
            elif line.startswith("+++ "):
                new_file = path(line[4:])
                file = old_file if new_file == "/dev/null" else new_file
                if new_file == "/dev/null":
                    deleted.append(file)
        elif line.startswith("+"):
            added.append({"file": file, "line": new_line, "text": line[1:]})
            new_line += 1
        elif line.startswith("-"):
            removed.append({"file": file, "old": old_file, "line": old_line, "text": line[1:]})
            old_line += 1
        elif line.startswith(" "):
            old_line += 1
            new_line += 1
    return added, removed, deleted


# --- CONSTRAINTS.md rule comparison (as in the reference) --------------------------------------

MIN_BEFORE = re.compile(
    r"(>=|>|≥|at least|minimum|\bmin\b|no less than|not fall|not drop|not (?:fall|drop) below)\s*$"
)
MAX_BEFORE = re.compile(r"(<=|<|≤|at most|maximum|\bmax\b|no more than|under|below|not grow|not exceed)\s*$")
MIN_AFTER = re.compile(r"^\s*\S*\s*(?:\|\s*)?(or more|or higher|must not fall|must not drop)")
MAX_AFTER = re.compile(r"^\s*\S*\s*(?:\|\s*)?(or less|or lower|must not grow|must not exceed)")
EXCEPTION_ROW = re.compile(r"^\| *(W|E)\d+ *\|")
# A row of the "Retired tests" table: a test (or some of its assertions) removed because an approved spec decision
# removed the behaviour it tested. It must cite the spec file and the decision id, e.g. "SPEC-timer-core.md D8".
RETIRED_ROW = re.compile(r"^\| *R\d+ *\|")
RETIRED_JUSTIFIED = re.compile(r"SPEC-[\w-]+\.md\s+D\d+")


def rule_key(text):
    s = text.strip()
    if s.startswith("|"):
        cells = [c.strip() for c in s.split("|") if c.strip()]
        return cells[0] if cells else ""
    if re.match(r"^[-*] ", s):
        return s[2:].split(":")[0].strip()
    return None


# A row's own direction, for numbers that carry none: "must not fall" and "≥" make every such number a minimum.
ROW_MIN = re.compile(r"must not (?:fall|drop)|at least|≥|>=|or more|or higher")
ROW_MAX = re.compile(r"must not (?:grow|exceed)|must stay under|at most|≤|<=|or less|or lower")
# A bound written in the Measured table's Direction column, such as "must stay under 5s" or "grows to ≤ 10".
BOUND_MIN = re.compile(r"(?:not (?:fall|drop) below|at least|≥|>=)\s*(\d+(?:\.\d+)?)")
BOUND_MAX = re.compile(r"(?:under|at most|≤|<=|not exceed)\s*(\d+(?:\.\d+)?)")
NUMBER = re.compile(r"\d+(?:\.\d+)?")


def row_direction(text):
    is_min, is_max = bool(ROW_MIN.search(text)), bool(ROW_MAX.search(text))
    return "min" if is_min and not is_max else "max" if is_max and not is_min else None


def cells(text):
    return [c.strip() for c in text.strip().strip("|").split("|")]


def measured_keys():
    """Rule keys of the rows in "Measured, not yet enforced": their Today column is a record, not a bar."""
    try:
        with open("CONSTRAINTS.md") as f:
            text = f.read()
    except FileNotFoundError:
        return set()
    section = re.search(r"^## Measured[^\n]*\n(.*?)(?=^## |\Z)", text, re.S | re.M)
    rows = section[1].split("\n") if section else []
    return {rule_key(r) for r in rows if r.startswith("|")} - {None, ""}


def compare_measured(before, after):
    """A Measured row: the Direction column's bound must not loosen, and Today must stay inside it, or, with no
    bound, must not move against the column's direction. The reason column is history and is not compared."""
    old, new = cells(before), cells(after)
    if len(old) < 3 or len(new) < 3:
        return "threshold-removed"
    if directed_verdict(thresholds(old[2]), thresholds(new[2]), None):
        return "threshold-loosened"
    was, now = NUMBER.search(old[1]), NUMBER.search(new[1])
    if not now:
        return "threshold-removed" if was else None
    today = float(now[0])
    low, high = BOUND_MIN.search(new[2]), BOUND_MAX.search(new[2])
    if low or high:
        out = (low and today < float(low[1])) or (high and today > float(high[1]))
        return "measured-out-of-bound" if out else None
    trend = row_direction(new[2])
    if was and trend and ((trend == "min" and today < float(was[0])) or (trend == "max" and today > float(was[0]))):
        return "measured-regressed"
    return None


def directed_verdict(before, after, row):
    """Compare two rows' numbers position by position within each direction. A number with no direction of its
    own takes the row's; with neither, any change is reported."""
    before = [(n, d or row) for n, d in before]
    after = [(n, d or row) for n, d in after]
    for direction in ("min", "max", None):
        was = [n for n, d in before if d == direction]
        now = [n for n, d in after if d == direction]
        for i, b in enumerate(was):
            if i >= len(now):
                return "threshold-removed"
            if now[i] == b:
                continue
            if (direction == "min" and now[i] < b) or (direction == "max" and now[i] > b) or direction is None:
                return "threshold-loosened" if direction else "threshold-changed"
    return None


def thresholds(text):
    out = []
    for m in re.finditer(r"\d+(?:\.\d+)?", text):
        before = text[max(0, m.start() - 24) : m.start()].lower()
        after = text[m.end() : m.end() + 40].lower()
        if MIN_BEFORE.search(before) or MIN_AFTER.search(after):
            direction = "min"
        elif MAX_BEFORE.search(before) or MAX_AFTER.search(after):
            direction = "max"
        else:
            direction = None
        out.append((float(m[0]), direction))
    return out


def compare_rules(added, removed, flag, at, at_base):
    removed_rules = [l for l in removed if CONSTRAINTS.search(l["file"]) and rule_key(l["text"]) is not None]
    added_rules = [l for l in added if CONSTRAINTS.search(l["file"]) and rule_key(l["text"]) is not None]
    measured = measured_keys()
    for r in removed_rules:
        a = next((x for x in added_rules if rule_key(x["text"]) == rule_key(r["text"])), None)
        if a is None:
            if not (EXCEPTION_ROW.match(r["text"].strip()) or RETIRED_ROW.match(r["text"].strip())):
                # dropping an exception or a retirement tightens: silent
                flag("rule-removed", at_base(r))
            continue
        if rule_key(r["text"]) in measured:
            verdict = compare_measured(r["text"], a["text"])
        else:
            row = row_direction(a["text"])
            verdict = directed_verdict(thresholds(r["text"]), thresholds(a["text"]), row)
        if verdict:
            flag(verdict, f"{at_base(r)} -> {at(a)}")


# --- retired tests -----------------------------------------------------------------------------


def retired_tests():
    """(file, test name) pairs listed in CONSTRAINTS.md "Retired tests". A name of `*` retires the whole file."""
    try:
        with open("CONSTRAINTS.md") as f:
            text = f.read()
    except FileNotFoundError:
        return set()
    section = re.search(r"^## Retired tests[^\n]*\n(.*?)(?=^## |\Z)", text, re.S | re.M)
    pairs = set()
    for row in (section[1].split("\n") if section else []):
        if not RETIRED_ROW.match(row.strip()):
            continue
        target = cells(row)[1].strip("`")
        file, _, name = target.partition(" › ")
        pairs.add((file.strip().strip("`"), name.strip().strip("`")))
    return pairs


def is_retired(retired, file, name):
    return (file, name) in retired or (file, "*") in retired


# --- assertions per test ------------------------------------------------------------------------

TEST_FUNC = re.compile(r"\bfunc\s+(\w+)\s*\(")


def test_assertions(source):
    """Assertion count per test in a Swift test file, keyed by name (and occurrence, for repeated names). A test
    is an XCTest `func test…(` or a function whose attributes, after the previous closing brace, include
    `@Test`. The body runs from the first `{` after the name to its matching `}`."""
    counts, seen = {}, {}
    for m in TEST_FUNC.finditer(source):
        name = m[1]
        window = source[max(0, m.start() - 600) : m.start()]
        is_test = name.startswith("test") or "@Test" in window[window.rfind("}") + 1 :]
        start = source.find("{", m.end())
        if not is_test or start < 0:
            continue
        depth, end = 0, start
        for end in range(start, len(source)):
            depth += {"{": 1, "}": -1}.get(source[end], 0)
            if depth == 0:
                break
        seen[name] = seen.get(name, 0) + 1
        counts[f"{name}#{seen[name]}"] = len(ASSERTION.findall(source[start : end + 1]))
    return counts


def removed_test_names(base, f):
    """Names of tests in the base version of `f` that the working version no longer has."""
    old_source = git("show", f"{base}:{f}")
    if old_source is None:
        return set()
    try:
        with open(f) as handle:
            new_source = handle.read()
    except FileNotFoundError:
        new_source = ""
    names = lambda source: {key.split("#")[0] for key in test_assertions(source)}
    return names(old_source) - names(new_source)


def compare_test_assertions(base, files, flag, retired):
    """A test that is still there must keep its assertions, unless it is listed in "Retired tests". A test that was
    removed is the per-file test count's business; a rewritten test under a new name starts fresh."""
    for f in sorted(files):
        old_source = git("show", f"{base}:{f}")
        if old_source is None:
            continue
        try:
            with open(f) as handle:
                new_source = handle.read()
        except FileNotFoundError:
            continue
        old, new = test_assertions(old_source), test_assertions(new_source)
        for key, was in sorted(old.items()):
            if key in new and new[key] < was and not is_retired(retired, f, key.split("#")[0]):
                flag("assertion-removed", f"{f} ({key.split('#')[0]}: {was - new[key]} fewer)")


# --- Chrono-specific guards --------------------------------------------------------------------


def compare_guarded(added, removed, flag, at_base):
    for file_pattern, line_pattern, kind in GUARDED:
        fp, lp = re.compile(file_pattern), re.compile(line_pattern)
        gone = [l for l in removed if fp.search(l["file"]) and lp.search(l["text"])]
        new = [l for l in added if fp.search(l["file"]) and lp.search(l["text"])]
        for r in gone:
            if kind == "flag":
                if not any(n["text"].strip() == r["text"].strip() for n in new):
                    flag("check-weakened", at_base(r))
                continue
            was = lp.search(r["text"])[1]
            if not new:
                if kind != "date":
                    flag("threshold-removed", at_base(r))
                continue
            now = lp.search(new[0]["text"])[1]
            looser = {"min": lambda: float(now) < float(was), "max": lambda: float(now) > float(was),
                      "date": lambda: now > was}[kind]()
            if looser:
                flag("threshold-loosened", at_base(r))


def compare_swift_format(base, flag):
    """Compare .swift-format as JSON: a rule switched off or a longer lineLength loosens."""
    old_text = git("show", f"{base}:.swift-format")
    try:
        with open(".swift-format") as f:
            new = json.load(f)
    except FileNotFoundError:
        if old_text is not None:
            flag("check-weakened", ".swift-format (file deleted)")
        return
    except ValueError:
        flag("check-weakened", ".swift-format (no longer valid JSON)")
        return
    if old_text is None:
        return
    old = json.loads(old_text)
    for rule, enabled in old.get("rules", {}).items():
        if enabled and not new.get("rules", {}).get(rule, False):
            flag("check-weakened", f".swift-format rule {rule} switched off")
    if new.get("lineLength", 0) > old.get("lineLength", 0):
        flag("threshold-loosened", ".swift-format lineLength")


def compare_all_cases(added, removed, flag, at_base):
    """In a test file, fewer `X.allCases` than before narrows parameterized tests to fewer cases. Counted per file and
    name, so a test moved within the file is not a narrowing."""
    code = lambda text: text.split("//")[0]  # a comment naming the cases runs none
    count = lambda lines, f, name: sum(code(l["text"]).count(name) for l in lines if l["file"] == f)
    for f in sorted({r["file"] for r in removed if TEST_FILE.search(r["file"])}):
        for name in sorted({n for r in removed if r["file"] == f for n in ALL_CASES.findall(r["text"])}):
            lost = count(removed, f, name) - count(added, f, name)
            if lost > 0:
                flag("test-made-easier", f"{f} ({name}: {lost} fewer)")


def read_text(path):
    try:
        with open(path) as f:
            return f.read()
    except FileNotFoundError:
        return None


def makefile_recipe(text, target):
    """The recipe of `target` in a Makefile's text: the tab-indented lines after `target:`, or None without one."""
    if text is None:
        return None
    out, inside = [], False
    for line in text.split("\n"):
        if inside and line.startswith("\t"):
            out.append(line.strip())
        elif inside:
            break
        if re.match(rf"^{re.escape(target)}\s*:", line):
            inside = True
    return "\n".join(out) if inside else None


# --- main --------------------------------------------------------------------------------------


def main():
    top = git("rev-parse", "--show-toplevel")
    if not top:
        bail("not inside a git work tree")
    os.chdir(top.strip())

    base = parse_base(sys.argv[1:])
    merge_base = git("merge-base", base, "HEAD")
    if not merge_base:
        bail(f"no merge base against {base}")
    merge_base = merge_base.strip()

    tracked = git("diff", "--src-prefix=a/", "--dst-prefix=b/", "--unified=0", merge_base, "--")
    if tracked is None:
        bail(f"could not diff against {merge_base}")
    untracked_list = git("ls-files", "--others", "--exclude-standard")
    if untracked_list is None:
        bail("could not list untracked files")
    parts = [tracked]
    for f in filter(None, untracked_list.split("\n")):
        d = git("diff", "--src-prefix=a/", "--dst-prefix=b/", "--no-index", "--unified=0", "/dev/null", f, diff_exit=True)
        if d is None:
            bail(f"could not diff untracked file {f}")
        parts.append(d)
    added, removed, deleted = collect("\n".join(parts))

    findings = []
    flag = lambda rule, where: findings.append((rule, where))
    at = lambda l: f"{l['file']}:{l['line']}"
    at_base = lambda l: f"{l['old']}:{l['line']} (removed)"

    notices = []
    retired = retired_tests()
    for l in added:
        file, text = l["file"], l["text"]
        if SECRETS.search(text):
            flag("secret", at(l))
        if CONSTRAINTS.search(file) and EXCEPTION_ROW.match(text.strip()):
            flag("new-exception", at(l))
        if CONSTRAINTS.search(file) and RETIRED_ROW.match(text.strip()):
            if RETIRED_JUSTIFIED.search(text):
                notices.append(("retired-test", at(l)))
            else:
                flag("retired-test-unjustified", f"{at(l)} (cite SPEC-<module>.md and a decision id)")
        if not CODE.search(file) or file == "scripts/floor_guard.py":  # the guard names its patterns
            continue
        if SUPPRESSIONS.search(text):
            flag("silenced-checker", at(l))
        if STUBS.search(text):
            flag("unfinished-work", at(l))
        if SKIPS.search(text) or (TEST_FILE.search(file) and TRAIT_SKIPS.search(text)):
            flag("test-made-easier", at(l))
        if file.endswith(".swift") and COMPILED_OUT.search(text):
            flag("test-made-easier" if TEST_FILE.search(file) else "unfinished-work", at(l))
        if (TEST_FILE.search(file) or file == "Makefile") and FORCED_TRUE.search(text):
            flag("test-made-easier" if TEST_FILE.search(file) else "check-weakened", at(l))

    # 2b. Test files deleted; tests removed from test files that stayed (counted per file, so a moved test
    # is not a removal); assertions removed from a test that stayed (counted per test, by name).
    # Tests listed in "Retired tests" may go; every other removal is still a finding.
    for f in deleted:
        if TEST_FILE.search(f) and not is_retired(retired, f, "*"):
            flag("test-deleted", f"{f} (file deleted)")
    touched = {l["file"] for l in removed if TEST_FILE.search(l["file"]) and l["file"] not in deleted}
    for f in touched:
        lost = sum(len(TEST_DECL.findall(l["text"])) for l in removed if l["file"] == f)
        gained = sum(len(TEST_DECL.findall(l["text"])) for l in added if l["file"] == f)
        allowed = sum(1 for name in removed_test_names(merge_base, f) if is_retired(retired, f, name))
        if lost - allowed > gained:
            flag("test-removed", f"{f} ({lost - allowed - gained} fewer)")
    compare_test_assertions(merge_base, touched, flag, retired)

    compare_all_cases(added, removed, flag, at_base)
    for l in removed:
        if GUARD_SCRIPTS.search(l["old"]) and l["text"].strip():
            flag("check-weakened", at_base(l))
    for recipe in GUARDED_RECIPES:
        was = makefile_recipe(git("show", f"{merge_base}:Makefile"), recipe)
        if was is not None and was != makefile_recipe(read_text("Makefile"), recipe):
            flag("check-weakened", f"Makefile ({recipe} recipe changed)")

    compare_rules(added, removed, flag, at, at_base)
    compare_guarded(added, removed, flag, at_base)
    compare_swift_format(merge_base, flag)
    for f in sorted({l["file"] for l in added + removed if ENTITLEMENTS.search(l["file"])}):
        flag("entitlements-changed", f"{f} (spec: ask first)")

    for rule, where in notices:
        print(f"floor-guard: notice [{rule}] {where}")
    if not findings:
        print("floor-guard: clean")
        return 0
    print(f"floor-guard: {len(findings)} floor violation(s):", file=sys.stderr)
    for rule, where in findings:
        print(f"  [{rule}] {where}", file=sys.stderr)
    print(
        "\nEach is a move that lowers the bar. Fix the code, or route it through a tracked exception"
        " in CONSTRAINTS.md (which this guard also reports, so a human sees it).",
        file=sys.stderr,
    )
    return 1


if __name__ == "__main__":
    sys.exit(main())
