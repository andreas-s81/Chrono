# Spec: command-palette — V1

Status: implemented 2026-12-06, written autonomously, **pending your review**. Nothing here was approved by you. The UI flow has run and passes (2026-12-06): see "Unverified".

Module id: `command-palette` (capability map row 13, the last V1 module). Depends on: `tracker`, `tags`, `app-shell`. Inherits `SPEC-foundation.md`; only differences and additions are written here. Foundation puts the code in `ChronoCore/Search` and `ChronoFeatures/CommandPalette`.

There is no Stitch design for the palette. The words of the source documents are: "⌘K: Open Global Command Palette & Search. Searches past entries, tags, and navigation destinations" (documentation package), and the toolbar field "Quick search or command…" which app-shell already built as a launcher button.

## Objective

Reach anything from the keyboard: press ⌘K (or click the toolbar field), type a few letters, press Return, and land on the screen, the tag, or the entry.

**In scope:** a palette sheet on the main window; search over navigation destinations, tags and finished entries; choosing a result; the registered `openCommandPalette` action; the shell slot that presents it.

**Not in scope:** running commands such as "start timer" or "new entry" (those have their own shortcuts and the tracker's hint bar; D2); searching inside the active session; fuzzy or typo-tolerant matching; search history and "recent searches"; search from the menu-bar panel; a search store API (D4); highlighting the matched letters.

## Decisions

Marked **!** where they depart from a source document or need your review.

| # | Question | Decision |
|---|---|---|
| D1 | Where it appears | A **sheet** on the main window, 520 pt wide, with the search field on top and results below. A sheet gets Esc, focus, and "one at a time" from the system. ⌘K and the toolbar field both open it. They do nothing while **any** sheet, alert, confirmation dialog or file panel is attached to the window (entry and tag editors, the timer's questions, delete confirmations, the restore alert, save and open panels, the idle prompt), so typed work is never thrown away: `canPresent` asks the key window whether it has an attached sheet (the same test `SpaceKeyMonitor` uses). A popover is not a sheet and doesn't block. The menu-bar panel does not open it. **Both ways:** while the palette is presented, ⌘N, ⌘T, the timer's questions and the like do nothing: the tracker's `otherEditorIsOpen` and the `newTag` handler also read the palette's `isPresented`, composed with the timeline's own closure (one assignment, not two), because app commands still fire while a sheet is attached. |
| D2 **!** | "Command" | Despite the field's prompt ("Quick search or command…"), V1 has **no commands**: the palette finds things and goes there. Timer and entry commands already have visible shortcuts, and a second way to start a timer would need its own questions (lunch, too short) in a list. Navigation destinations are the only "command-like" results. The toolbar prompt is **not reworded**: it belongs to app-shell's approved design and the quoted design text. |
| D3 | What is searched | **Destinations**: the six routes, by the sidebar's name (Timer, Timeline, Analytics, Projects & Tags, Settings, Backup & Export) and also by the full screen title (Live Tracker, Weekly Timeline, Schedule & Workweek…), so "timer", "tracker" and "workweek" all find their screen; the row shows the sidebar's name; the keycap of each shows. **Tags**: name, short code, description and type, archived ones too (marked "Archived"). **Entries**: title, notes and the names of their tags, finished entries only. |
| D4 | How | Pure: `SearchTerms` in `ChronoCore/Search` splits the query at whitespace; a candidate matches when **every term** appears in at least one of its fields, ignoring case and diacritics. No new store method: the palette loads the tags and **all entries once when it opens** (10,000 entries fetched in 93 ms including the JSON export in the data-portability run, and the fetch alone is asserted under 150 ms here) and filters in memory on each keystroke (asserted under 50 ms for 10,000). To keep that safe in a Debug build, entries are sorted newest first once at load and the text of each candidate is **folded once** (case and diacritics removed) when it is loaded, so a keystroke folds only the query and does a plain `contains`. The list is a snapshot: an entry saved while the sheet is open is not in it; closing and reopening refreshes. |
| D5 | Order and limits | Sections in this order: **Go To**, **Tags**, **Entries**. Destinations: all that match. Tags: at most 5, in sidebar order with archived ones after the rest. Entries: at most 8, newest first. A section with no match is not shown. With an empty query: all destinations, the first 5 tags, and the 5 newest entries. |
| D6 | Choosing | Return or a click chooses; ↑/↓ move the highlight (wrapping is not done: it stops at the ends); the first result is highlighted when results change. Destination → select that route. Tag → select Projects & Tags and focus the tag's card (the sidebar's action, tags D14); **`focus` is extended to switch "Show Archived" on when the tag is archived**, since otherwise the card is hidden and nothing would show (tags change, with a test). Entry → select Timer and open the entry in the tracker's editor sheet (the same sheet a row opens). The palette closes first and the action runs when its sheet has finished closing, so two sheets never overlap. A choice still pending when the palette is **presented again** (a sheet that never reported closing, such as one whose window closed) is dropped, never run late. **Esc** is handled by the same key monitor as ↑/↓ (D9), not left to the sheet, because a focused field editor sees the key first and a sheet has no automatic Esc without a cancel button. |
| D7 | No result | "No matches for “…”" in the list area, with VoiceOver reading it. |
| D8 | Failure | If loading entries or tags fails, the palette still shows destinations and a line with the error; the next opening tries again. |
| D9 **!** | Accessibility and keys | The list is a single column of buttons; an entry without a title reads "No title" (the tracker's own placeholder, `TrackerViewStrings.untitled`); each row is one element reading "<title>, <kind>" (for example "Deep work, entry, 2 hours, Dec 5"); the field is labelled "Search"; the highlighted row has the selected trait. Keyboard use needs no mouse. The audit in the UI flow checks the rest. **Keys:** the field takes focus when the sheet opens: the key monitor hands the sheet's first text field the first-responder status (the search well's own focus state is internal to `ChronoSearchField`). Return is `.onSubmit`. **↑/↓ use a local key monitor** (like `SpaceKeyMonitor`), because the text field's editor may consume arrow keys before `onKeyPress` sees them; the monitor watches only the palette's own window and acts only on ↑/↓ without modifiers. Whether it works with the real field editor is on the Unverified list. |
| D10 | Not tracked | The query is never stored or logged. |
| D11 | Window state | The palette sits in the main window. The menu item reopens a closed window first (`ShellAction.showsWindow` is true for it, and `ActionMenuItem` does so before performing); the model's `isPresented` is then already true when the new window's `RootView` is built. Unverified (see below). |

## Design

**`ChronoCore/Search`** (pure): `SearchTerms` (`init(_ query:)`, `isEmpty`, `matches(folded fields: [String]) -> Bool`, `static func fold(_ text: String) -> String`): candidates are folded once with `fold`, the query once in `init`.

**`ChronoFeatures/CommandPalette`**:
- `CommandPaletteViewModel` (`@MainActor @Observable`): `isPresented`, `query`, `sections`, `highlighted`, `failure`, `isLoaded`; `present()`, `load()`, `move(by:)`, `chooseHighlighted()`, `choose(_:)`, `didDismiss()`. It takes the stores, an injected `Actions` (`go(route)`, `show(tag:)`, `open(entry:)`) and a `canPresent` closure.
- `PaletteItem` (`.destination(ShellRoute)`, `.tag(Tag)`, `.entry(TimeEntry)`), `PaletteSection`.
- `CommandPaletteSheet` (view), `PaletteRow`, `PaletteStrings`, `PaletteViewStrings`, `PaletteIdentifiers`, previews.

**Probed 2026-12-06 in the running app (in-memory store, screen locked):** presenting attaches the sheet to the main window; choosing a destination closes it and then selects the route; choosing an entry from another route opens the tracker's editor; the editor blocks the palette.

**Changes to other modules:** `app-shell` gets the `sheet` slot (written into `SPEC-app-shell.md` "Slots" first); `tags` changes `TagsScreenViewModel.focus` to reveal an archived tag.

**Shell change:** `ShellContent` gets one more optional slot, `sheet: ShellSheet?` (`isPresented`, `setPresented`, `onDismiss`, `content`), which `RootView` presents with `.sheet(isPresented:onDismiss:)`. The shell stays ignorant of the palette's types (NFR AR8).

**Wiring (`App/`)**: `PaletteWiring` builds the view model from the stores and the other modules' actions, registers the handler for `ShellAction.openCommandPalette`, and fills `ShellContent.sheet`.

**No setting, no migration, no store change.**

## Testing Strategy (additions)

| Level | Covers |
|---|---|
| Core | `SearchTerms`: empty, one term, several terms (all must match), case, diacritics ("café" ↔ "cafe"), whitespace and punctuation, no fields |
| View models | sections and their order; the limits; the empty query; tags by name, code, description and type, archived marked; entries by title, notes and tag name; newest first; highlight starts on the first result, moves, stops at the ends, resets when the results change; choosing each kind calls the right action **after** `didDismiss`; closing without choosing does nothing; load failure keeps destinations; `canPresent == false` ignores `present()` |
| Performance | load of 10,000 entries on GRDB under 150 ms and one filter pass under 50 ms (`PerformanceTests`) |
| Rendering | the sheet with results, with no results, with the load failure, both themes |
| UI flow (the 10th and last) | ⌘N and Save make an entry; ⌘K, type "tags", Return lands on Projects & Tags; ⌘K with an empty query, click the entry row, the tracker's editor opens, Cancel; audit with the palette open |
| By hand | see "Unverified" |

**Unverified until the UI flow has run (the screen is locked), most important first:**

1. ~~An entry chosen from the palette opens the tracker's editor, also when coming from another route~~ **Probed in the running app (in-memory, screen locked):** from Projects & Tags, choosing an entry selected Timer and the editor sheet attached to the window. The UI flow still has to confirm the editor's content.
2. ↑/↓ reach the highlight while the field has focus (D9).
3. The field has focus the moment the sheet opens, so typing works at once.
4. ⌘K with the window closed reopens it with the palette showing (D11).
5. `canPresent` with an alert or a panel up (the editor sheet case was probed: blocked while it was open, allowed after it closed). **Fixed from a first version** that asked the key window; a sheet is itself the key window, so it now asks every window.

## Success Criteria

1. ⌘K and the toolbar field open the palette; they do nothing while an editor sheet is open.
2. Typing narrows the results as in D3–D5; an empty query shows the defaults.
3. Return or a click on a destination, tag or entry goes there as in D6, with no overlapping sheets.
4. Esc closes without any action.
5. With 10,000 entries: reading them from GRDB takes under 150 ms, indexing them (on the main actor, when the palette opens) under 150 ms, and a keystroke filters in under 50 ms. Measured in Debug: 68 ms, 51 ms and 14 ms (the slowest keystroke, a query nothing matches).
6. `make check-task` green; `CommandPaletteViewModel.swift` ≥ 90%; catalog, typed identifiers, previews and rendering in both themes; no new boundary or floor finding.
7. Entering the V1 budget: UI flows ≤ 10.

## Open Questions

None that block. D2 (no commands) and D4 (no store API, entries loaded when it opens) are listed for your review in `tasks/decisions-autonomous.md`.
