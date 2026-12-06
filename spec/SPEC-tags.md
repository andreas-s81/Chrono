# Spec: tags — V1

Status: approved (2026-12-05); implemented. Deviations found while building are in "Implementation notes".
Module id: `tags` (see `spec/capability-map.md`). Depends on: `persistence`, `app-shell` (and `timer-core`'s `TimerService` for "Start", which `persistence` already sits under).
Inherits tech stack, commands, layout, code style, testing, boundaries and Non-Functional Requirements from `spec/SPEC-foundation.md`. Only differences and additions are listed here.

Visual source of truth: `spec/stitch_macos_personal_time_tracker/chrono_tags_lightweight_projects/` (`code.html`; its `screen.png` rendered only one card, so the HTML decides), and the sidebar in `chrono_active_tracker_today/screen.png`.

## Objective

Let the user manage the tags (the "lightweight projects" or "project buckets" of the design; one entity, map interpretation 2) that every entry is filed under: create, edit, colour, describe, give a weekly target, archive, delete and reorder them, see how far each one is this week and in total, and start a timer from one. The sidebar's PROJECTS & TAGS section lists them with this week's hours.

Users: you, managing your own categories. Other modules read tags through `TagStore` as before (`tracker`'s tag input, `timeline`'s legend, `analytics`' donut, `command-palette`).

Done looks like this:
- the Projects & Tags screen (⌘4, or the sidebar section header) shows every active tag as a card (grid) or a row (table), with this week's progress against its target, all-time time, type and a Start button;
- ⌘T, the sidebar `+` and the "New Project Bucket" card open one create sheet with a live preview; the same sheet edits a tag;
- archive, unarchive, delete (with a confirmation that says how many entries lose the tag), reorder by drag or by menu;
- the sidebar lists active tags in order, each with this week's hours, and updates within 1 s of a change.

**In scope:** the `Tag` model's new fields and migration, the totals queries and their observation, the tags screen (grid, table, filter, summary tiles), the create/edit sheet, archive/delete/reorder, Start, the sidebar projects-list slot, the `newTag` action handler, and a day-change source shared with `schedule`.

**Not in scope** (owned elsewhere): picking tags for an entry or session (`tracker`, `timeline`, `menu-bar`); tag colours in charts (`analytics`); comparing tag targets with the schedule's weekly target (`schedule` could add it later; not in V1); merging two tags (deferred).

## Decisions taken in this spec (2026-12-05)

Approved 2026-12-05. You decided D6 (archive, and delete with confirmation); the others were proposed and approved as written.

| # | Question | Decision |
|---|---|---|
| D1 | Short code | Optional. 2–4 characters, `A`–`Z` or `0`–`9`, starting with a letter, stored uppercase, **unique ignoring case** across all tags, archived ones included. Not derived automatically: the sheet shows the first three letters of the name as a dimmed placeholder, and only a typed code is saved (the design's preview showed `UNT`, but storing it silently would make two tags collide). |
| D2 | Description and type | `summary`: optional, ≤ 200 characters, one line. `kind`: optional free text, ≤ 24 characters (Personal, Ops, Health…), with the kinds already in use offered as suggestions. The design's create sheet has neither field; the cards show both, so the sheet gains them. |
| D3 | Weekly target | Optional. 0.5 h to 100 h in 0.5 h steps. No target means no progress bar ("No target"). Tag targets are independent of the schedule's weekly target. |
| D4 | Which entries count for a week or a day | **An entry counts toward the period in which it starts** (map: splitting at midnight belongs to `timeline` and `analytics`). This changes `EntryStore`'s totals from "overlaps the interval" to "starts in the interval", so an entry crossing Sunday midnight no longer counts in two weeks. The running session is **not** counted on this screen or in the sidebar: committed entries only, so nothing here ticks. |
| D5 | Week | The calendar week of the injected `Calendar` (first weekday from the locale, NFR MN6). It rolls over through a day-change source (below), not a timer. |
| D6 | Removing a tag | **Archive** is the normal action: the tag disappears from the sidebar, pickers and the default grid, keeps its history, stays on existing entries and on a running session, and can be unarchived. **Delete** is also offered, from the card's menu only, and asks first: "Delete #writing? 37 entries will lose this tag. The entries stay in your log." Delete uses the existing `TagStore.delete` (removes the tag from entries and the session). |
| D7 | Summary tiles | Three tiles: **Weekly Target Cap** (sum of active tags' targets, "37.0 hrs/wk"), **This Week** (logged this week across all entries vs the cap), **All-Time** (total logged and the number of entries, "536h 45m · 1,248 entries"). The design's "Deep Focus Ratio" (undefined) and "Billable Allocations" (no billable, map interpretation 3) are not built. |
| D8 | Start | `TimerService.start(SessionDraft(title: "", tagIDs: [tag.id], notes: nil))`, which switches if a session exists (timer-core D2). It does not navigate. While a running session's first tag is this tag, the button reads "Recording" and is disabled. |
| D9 | Reorder | Drag a card onto another card's position in the grid (`Transferable` tag id). For the keyboard, the card menu has Move Up and Move Down (`⌥⌘↑`/`⌥⌘↓` while a card has focus). The table and the sidebar show the same order; neither is a drag source in V1. Archived tags keep their `sortOrder` and return to it when unarchived. |
| D10 | Name input | Typing a space inserts `-`; a leading `#` is dropped; case is kept (the design lowercased everything, but `Tag` allows any case). Any other character `Tag.validated()` rejects shows an inline message and disables Save. A name that collides ignoring case shows "#writing already exists" (from `.duplicateTagName`). |
| D11 | Default colour | The first of design-system's 8 presets no active tag uses; the first preset if all are used. The sheet offers exactly those 8 swatches (design-system's palette, not the 6 theme tokens in the HTML). |
| D12 | Grid or table | A toggle in the header; the choice is kept in `UserDefaults` (UI state, like the shell's last route) under `TagsDefaultsKey.viewMode`. Default: grid. |
| D13 | Filter | "Filter tags…" matches name, short code, kind and description, ignoring case and diacritics. A "Show Archived" toggle beside it adds archived tags (dimmed, with Unarchive in place of Start). The header count reads "5 Active Buckets" whatever the filter. |
| D14 | Sidebar row | Colour dot, name (no `#`), this week's hours in `DurationFormat.hoursCompact` (`18h`, `45m`, `0h`; floors to whole hours from 1 h on). Clicking selects the tags route and focuses that tag's card; the context menu offers Start, Edit…, Archive. Focusing an **archived** tag (from the command palette) also switches "Show Archived" on, since its card would otherwise stay hidden. |
| D15 | Removed from the design | The per-tag "Start ⌘1…⌘5" (map interpretation 10), the "Billable" column and toggle, "$120/h", and "billable projects" in the subtitle, which becomes "Manage categories and weekly allocation goals." |
| D16 | Migration order | `tags` and `schedule` are built in parallel; **`tags` lands first** and takes migration `"v3"`. If the order changes, the ids are swapped when planning, since neither has run. |

## Domain Model

### `Tag` (changed, `ChronoCore/Model`)

```swift
public struct Tag: Identifiable, Sendable, Equatable, Codable {
    public var id: UUID
    public var name: String
    public var colorHex: String
    public var sortOrder: Int
    public var isArchived: Bool
    public var shortCode: String?        // D1, stored uppercase
    public var summary: String?          // D2, "description" in the UI
    public var kind: String?             // D2, "Type" in the UI
    public var weeklyTarget: Duration?   // D3
}
```

`validated()` adds, in this order after the existing rules: `.invalidShortCode` (D1 pattern), `.summaryTooLong(maximum: 200)`, `.kindTooLong(maximum: 24)`, `.weeklyTargetOutOfRange` (D3, and not a multiple of 30 min). It trims `summary` and `kind` and turns an empty one into `nil`, and uppercases `shortCode`. The limits are named constants (`Tag.maximumSummaryLength`, `Tag.maximumKindLength`, `TagTarget.range`, `TagTarget.step`, `ShortCode.lengthRange`), and a test asserts they match the SQL `CHECK`s (NFR MN2).

`PersistenceError` gains `.duplicateShortCode(String)`.

### Totals (changed, `ChronoCore/Stores`)

`EntryStore.totalActiveDuration(byTagIn:)` is **replaced** (its only callers are its contract tests, which move to the new API):

```swift
/// Count and active time of a set of entries.
public struct EntryTotals: Sendable, Equatable {
    public var entryCount: Int
    public var activeDuration: Duration
}

/// Totals over the entries that START in `interval` (nil = all time), D4.
public struct EntryTotalsReport: Sendable, Equatable {
    public var overall: EntryTotals                 // every entry once, tagged or not
    public var byTag: [Tag.ID: EntryTotals]          // an entry with two tags counts for both
}

// EntryStore
func totals(startingIn interval: DateInterval?) async throws -> EntryTotalsReport
/// Emits at once, then after every change that affects the result.
func observeTotals(startingIn interval: DateInterval?) -> AsyncThrowingStream<EntryTotalsReport, any Error>
```

GRDB: two aggregate queries in one read (`ValueObservation` over both); an index `timeEntry_startedAt` already exists. The fake computes the same from its entries, sharing `EntryRules.startsIn(_:_:)`.

### Day changes (`ChronoCore/Time` protocol, `ChronoSystem` adapter)

```swift
/// Emits after the local day changes (midnight, time zone or clock change), so views re-derive "this week".
public protocol DayChangeSource: Sendable {
    func dayChanges() -> AsyncStream<Void>
}
```

`SystemDayChangeSource` (`ChronoSystem`) listens to `.NSCalendarDayChanged` and `.NSSystemTimeZoneDidChange`. `ManualDayChangeSource` (`ChronoCore/Fakes`) lets tests send a change. `schedule` uses the same source.

### `TagWeek` (`ChronoCore/Tags`, pure)

`TagWeek.interval(containing: now, calendar:)` and `TagProgress(target:logged:)` with `fraction` (0…∞, not clamped: the bar shows overflow like design-system's progress ring) and `remaining`. `TagFilter.matches(_ tag:, query:)` (D13) and `TagPalette.defaultColor(for existing:)` (D11) are pure too.

## Schema v3 (migration `"v3"`)

```sql
ALTER TABLE tag ADD COLUMN shortCode TEXT
  CHECK (shortCode IS NULL OR (length(shortCode) BETWEEN 2 AND 4 AND shortCode GLOB '[A-Z]*' AND shortCode NOT GLOB '*[^A-Z0-9]*'));
ALTER TABLE tag ADD COLUMN summary TEXT CHECK (summary IS NULL OR length(summary) BETWEEN 1 AND 200);
ALTER TABLE tag ADD COLUMN kind TEXT CHECK (kind IS NULL OR length(kind) BETWEEN 1 AND 24);
ALTER TABLE tag ADD COLUMN weeklyTargetSeconds INTEGER
  CHECK (weeklyTargetSeconds IS NULL OR (weeklyTargetSeconds BETWEEN 1800 AND 360000 AND weeklyTargetSeconds % 1800 = 0));
CREATE UNIQUE INDEX tag_shortCode ON tag(shortCode COLLATE NOCASE) WHERE shortCode IS NOT NULL;
```

Existing tags get `NULL` everywhere and are otherwise unchanged. `SPEC-persistence.md` is updated to the v3 `Tag` and the new totals API when this module is implemented.

## Screens

All views live in `ChronoFeatures/Tags/`. View models: `TagsScreenViewModel` (screen, filter, tiles, view mode, reorder, archive, delete, Start), `TagEditorViewModel` (sheet), `TagsSidebarViewModel` (slot). Each observes `TagStore.observeTags` and `EntryStore.observeTotals` for this week and all time, and re-subscribes on a day change.

**Header** (left to right): overline "PERSONAL TAXONOMY · 5 Active Buckets", title "Projects & Tags", subtitle (D15); then `ChronoSearchField("Filter tags…")`, Show Archived toggle, grid/table segmented icons, primary pill "Create Tag" with `Keycap("⌘T")`.

**Tiles** (D7): three `StatTile`s in a row.

**Grid:** adaptive columns (min width a named `Layout` constant), one `ChronoCard` per tag:
- top row: `ColorDot`, `#name` (`TagPill` style text), short-code chip, `⋯` menu (Edit…, Move Up, Move Down, Archive / Unarchive, Delete…);
- description (one line, truncated; omitted if empty);
- "Weekly Progress" with `14h 20m / 18h` and a progress bar, or "No target";
- bottom: ALL-TIME `218h 40m`, TYPE `Personal` (omitted if empty), and the Start pill (D8).
- The last cell is the ghost "New Project Bucket" card (`+`), which opens the sheet.

**Table:** SwiftUI `Table`: Tag Name (dot + `#name`), Short Code, Weekly Target (`18.0h` or `—`), This Week, All-Time Logged, Start. Row double-click opens Edit; the context menu matches the card menu.

**Empty states:** no tags at all → only the ghost card and "Create your first tag to group your entries."; no match for the filter → "No tags match "xyz"." with a Clear Filter button.

**Create / edit sheet** (`.sheet(item:)`, title "Create Lightweight Tag" or "Edit Tag"):
- live preview at the top: dot, `#name` (or dimmed `#untitled`), short-code chip (or the dimmed placeholder, D1), "Target: 5.0h / week" (or "No weekly target");
- fields: Tag Name with a `#` prefix (D10), Color Accent (8 swatches, D11), Target Weekly Hours (stepper and field, 0.5 h steps, empty = none), Short Code (optional), Type (with suggestions, D2), Description;
- Cancel (Esc) and Save Tag (↵, disabled while invalid). Save maps `PersistenceError` to an inline message on the field it concerns (`.duplicateTagName`, `.duplicateShortCode`, `.invalidTag(…)`); anything else shows an alert and keeps the sheet open.

**Delete confirmation** (D6): `confirmationDialog` with the entry count from `byTag[id].entryCount`; the destructive button is "Delete Tag".

**Sidebar slot** (D14): `TagsSidebarList` under the PROJECTS & TAGS header: active tags only, in order, each row a button with accessibility label "Engineering, 18 hours this week". A long list scrolls with the sidebar.

**Wiring** (`App/`, composition only): fills `ShellContent.screens[.tags]` and `projectsList`; registers `ShellAction.newTag` with a handler that selects `.tags` and asks the screen's view model to present the create sheet; passes the sidebar a closure that selects `.tags` and focuses a tag. `Tags/` never references `Shell/` types (app-shell boundary): the closures come in through initialisers.

## Code Style (additions)

```swift
/// A tag's progress this week. Not clamped: 22h of an 18h target shows as 122% and an overflow bar.
public struct TagProgress: Sendable, Equatable {
    public let logged: Duration
    public let target: Duration

    public var fraction: Double { target > .zero ? logged / target : 0 }
    public var remaining: Duration { max(.zero, target - logged) }
}
```

- `DurationFormat.hoursCompact` (D14) and `DurationFormat.targetHours` (`18.0h`, one decimal, locale-aware) join the formatters in `ChronoCore/Format` (NFR MN6).
- Strings in `ChronoFeatures/Resources/Localizable.xcstrings` through `TagsStrings`; plurals ("1 entry", "37 entries") use the catalog's plural variants, never string concatenation (NFR MN5).
- Accessibility identifiers in `TagsAccessibilityID` (`tags.card.<name>`, `tags.create`, `tags.filter`, `tags.viewMode`, `tags.sheet.save`, `sidebar.tag.<name>`).
- `LogCategory.tags`: create, update, archive, unarchive, delete and reorder are logged at `.notice` with ids and counts only; names, descriptions and kinds never (NFR QA5).

## Testing Strategy (additions)

| Level | Location | Covers |
|---|---|---|
| Model | `ChronoCoreTests/TagValidationTests` | Every new rule and its boundary (D1–D3): `AB`, `ABCD`, `A`, `ABCDE`, `1AB`, `ab` → `AB`; 200 and 201 characters; 24 and 25; 0.5 h, 100 h, 100.5 h, 0.75 h; empty summary and kind become `nil`. Limits match the SQL `CHECK`s |
| Rules | `ChronoCoreTests/Tags/*` | `TagWeek` with first weekday Sunday and Monday and across a DST change; `TagProgress` at 0, 50, 100 and 122%, and with no target; `TagFilter` (name, code, kind, summary, case, diacritics); `TagPalette.defaultColor` (none used, some, all) |
| Migration | `ChronoDataTests/MigrationTests` | `"v3"` from a v2 fixture: columns added, every existing tag, entry and pause unchanged, `foreign_key_check` empty |
| Contract | `ChronoDataTests/TagStoreContractTests`, `EntryStoreContractTests` | On `.grdb` and `.inMemory`: the new fields round-trip; duplicate short code ignoring case throws `.duplicateShortCode` (archived tags included); `totals(startingIn:)` counts by start (an entry Sun 23:00–Mon 01:00 counts in the first week only), counts a two-tag entry once in `overall` and once per tag, and returns zeros for an empty store; `observeTotals` emits at once and within 1 s of an insert, update or delete |
| View model | `ChronoFeaturesTests/Tags/*` | With fakes, `FixedTimeSource`, a fixed `Calendar` and `ManualDayChangeSource`: tiles; filter; archive hides from the sidebar and keeps entries; unarchive restores order; delete asks with the right count and then removes the tag from entries; Move Up/Down; drag reorder; Start starts or switches and shows Recording; the sheet's live preview, name input rules (D10), default colour, every error mapped to its field; the week rolls over on a day change; view mode persists |
| Rendering | `ChronoFeaturesTests/TagsRenderingTests` | Grid, table, both empty states, the sheet and the sidebar list draw off-screen in both themes |
| UI smoke | `AppUITests/TagsFlowTests` | ⌘T from the Timer screen opens the sheet on Projects & Tags; create `#writing` with code `WRT` and 4 h target; it appears as a card and in the sidebar; archive it; it leaves the sidebar; Show Archived brings it back; with `performAccessibilityAudit()` |

## Boundaries (differences from foundation)

- **Always:** go through `TagStore` and `EntryStore`; start timers only through `TimerService`; confirm before Delete.
- **Ask first:** changing D4 (it changes every total in the app); adding a column beyond D1–D3.
- **Never:** delete a tag without the confirmation; rewrite entries when a tag is renamed, archived or re-coloured (identity is the UUID); show money or billable state.

## Success Criteria

1. Migration `"v3"` adds the four columns and the partial unique index; every v2 tag, entry and pause is unchanged; `foreign_key_check` is empty; the limits in `Tag` and the SQL agree (test).
2. Creating `#writing` with short code `wrt`, type `Ops`, description "Essays", target 4 h stores `WRT`, reads back identically from both stores, appears as a card and in the sidebar within 1 s. A second tag with code `Wrt` shows "WRT is already used by #writing" and isn't saved.
3. With entries this week of 3h 30m on `#writing`, the card shows `3h 30m / 4h` and an 88% bar, the sidebar row `3h`; with 4h 30m the bar shows overflow and 113%. An entry from Sunday 23:00 to Monday 01:00 (Monday-first week) counts in the earlier week only. After a day change into a new week, both show `0h` without relaunching.
4. Tiles for the design's five tags (targets 18, 7, 4, 3, 5 h) read "Weekly Target Cap 37.0 hrs/wk"; All-Time shows the sum of all entries, each counted once, and the entry count.
5. Archive hides the tag from the sidebar and the default grid, keeps it on its entries and on a running session, and Unarchive puts it back at its old position. Delete on a tag with 37 entries asks "37 entries will lose this tag", and after confirming the tag is gone and the 37 entries still exist without it.
6. Dragging the third card before the first, or Move Up twice with the keyboard, gives the same new order in the grid, the table and the sidebar, and it survives a relaunch.
7. Start on `#writing` with no session starts a running session tagged `#writing` with an empty title; with a 45 min session running, it commits that session first (timer-core D2). The card then shows Recording.
8. ⌘T on any screen, the sidebar `+` and the ghost card each open the create sheet on the tags screen; Esc closes it without saving; ↵ saves. Typing `deep work` gives `deep-work`; `#learning` gives `learning`; `a b!` shows the invalid-character message and disables Save.
9. Filter "ops" shows tags of type Ops and any whose name, code or description contains "ops"; no match shows the empty state; Clear Filter restores all.
10. Performance (Debug, this Mac), with 10,000 entries over 2 years and 50 tags: `totals(startingIn: nil)` under 50 ms; the screen shows its cards within 100 ms of ⌘4 (NFR QA1). Measured once and recorded in `CONSTRAINTS.md`.
11. `make check-task` is green; `ChronoCore`/`ChronoData` coverage ≥ 95% and the tags view-model files ≥ 90%; no new B1–B20 or floor finding; every string is in the catalog and every identifier a typed constant; `SPEC-persistence.md` is updated.

## Out of Scope (Deferred)

- **Merging two tags** (moving every entry from one to the other): not in the designs.
- **Per-tag start shortcuts** (`⌘1…⌘5` in the design): they clash with route shortcuts (map interpretation 10). A user-assignable shortcut could come later.
- **Monthly or all-time tag budgets:** only weekly targets in V1.
- **Warning when tag targets exceed the schedule's weekly target:** `tags` doesn't depend on `schedule`. Revisit after both ship.
- **Reordering in the sidebar or the table by drag:** grid drag and Move Up/Down cover it.
- **Hierarchical tags or tag groups by type:** `kind` is a label only.

## Implementation notes (written autonomously, for your review)

- **Reordering is off while a filter is typed:** Move Up/Down and drag would otherwise move a card past neighbours you can't see.
- **Drag payload:** the dragged item is the tag's id as plain text (`String` is `Transferable`), so no custom type needs declaring in the app's Info.plist.
- **The sheet reads the tags before opening.** ⌘T from another screen arrived before the screen had loaded any, which gave the wrong default colour and no type suggestions.
- **Accessibility audit exemptions** (`AppUITests/AccessibilityAudit.swift`): unnamed AppKit wrapper groups, "action missing" on a system menu button, parent/child findings naming no element, and contrast while a sheet dims the window. Everything else fails.
- **Found by the audit and fixed:** sidebar rows had lost their press action (VoiceOver could not activate them), gauges and tiles had no accessibility role, and one muted label was below contrast.
- **Criterion 10's "cards within 100 ms of ⌘4"** is measured as the data the screen needs arriving from SQLite (10 ms); the drawing itself was not instrumented.
- **Criterion 6's drag by mouse** is not covered by a test; the model behind it is.

## Open Questions

None.
