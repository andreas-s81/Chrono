# Spec: data-portability — V1

Status: implemented; the UI flow passes. A restore has not been run end to end in the real app: see "Unverified".

Module id: `data-portability` (capability map row 12). Depends on: `persistence`, `app-shell`. Inherits `SPEC-foundation.md`; only differences and additions are written here.

Visual source of truth: `spec/stitch_macos_personal_time_tracker/chrono_backup_export_data/`. The route, the ⌘E shortcut and the sidebar row exist (`app-shell`); this module replaces the placeholder screen.

## Objective

Never lose your time data, and never be locked into Chrono: automatic point-in-time copies of the database, a way back from one, and exports you can read elsewhere.

**In scope:** automatic snapshots (hourly, daily, weekly or on quit), "Run Backup Now", retention by count and age, the snapshot history with size and kind, verification of every snapshot, restore from a snapshot or a chosen file, and export as JSON, CSV, Markdown or a SQLite copy with a date range and include options.

**Not in scope:** cloud sync, end-to-end encryption and the recovery key, NAS/WebDAV (map interpretation 10); importing JSON or CSV; choosing another backup folder (D1); zip archives; merging a snapshot into current data.

## Decisions

**!** marks a departure from the design or an earlier document.

| # | Question | Decision |
|---|---|---|
| D1 **!** | Where snapshots go | **`Application Support/Chrono/Backups/` inside Chrono's container, always.** The design's "Backup Destination … Change…" is not built. Automatic backups to a folder you choose would need access that survives relaunch, i.e. a security-scoped bookmark. Apple's forum answers disagree on whether that needs the `files.bookmarks.app-scope` entitlement ([thread 798402](https://developer.apple.com/forums/thread/798402)) and report bookmarks going stale ([thread 779247](https://developer.apple.com/forums/thread/779247)). CLAUDE.md says to ask before changing entitlements, and nobody could be asked, so the entitlements are unchanged. **Reveal** shows the folder in Finder, and **Save a Copy…** on every snapshot writes it wherever you choose through the save panel (that needs no lasting access). If you want a chosen folder later, it is a small change once the entitlement is approved. |
| D2 | A snapshot | A consistent copy of the whole database made with SQLite's online backup (safe while Chrono writes; includes the WAL's content), in a file `chrono-<UTC yyyyMMdd-HHmmss>-<kind>.sqlite`. Kinds: `hourly`, `daily`, `weekly`, `quit`, `manual`, `restore` ("Before restore"). The history is read from the **files** (name and size), not from the database, so it survives a restore that replaces the database. |
| D3 | Frequency | **Hourly, Daily, Weekly, On Quit** (default Daily, in the setting `backup.policy`). Hourly: at most one automatic snapshot per 60 minutes; Daily: one per local calendar day; Weekly: one per 7 days; On Quit: one when Chrono quits, none while it runs. A timed frequency makes one at launch if due, then sleeps until the next due time (one wake per interval; nothing runs for On Quit), and re-evaluates every time it wakes (no separate day-change subscription: the Daily sleep already ends at the next midnight). A Mac that slept through the due time makes it when the sleep ends or at the next launch. "Due" is measured from the newest **automatic** snapshot of any kind, so switching from hourly to daily creates no backlog. Hourly with "keep 14" means 14 hours of history; that is what the choices say. |
| D4 | Retention | Keep the last **14, 30 (default), 60 or all** automatic snapshots; "Auto-prune older than 90 days" (on by default) also removes automatic snapshots older than that. **Manual and "Before restore" snapshots are never removed automatically** and don't count toward the number; you delete them yourself (confirmed). Pruning runs after every snapshot and when the policy changes. **The newest verified snapshot is never pruned**, whatever its age or kind, so a long absence or a short "keep" can't leave you with none. |
| D5 | Verification | Every snapshot is a **single self-contained file**: it is written in rollback-journal mode (not WAL), so verifying it leaves no `-wal` or `-shm` beside it, and the listing ignores any file that is not an exact snapshot name. Every snapshot is opened read-only right after it is made: SQLite `integrity_check` says `ok`, its migrations are known to this Chrono (**older schemas are accepted** and migrate forward at the next launch; a newer one is refused), and the number of entries is read. A snapshot that fails is **deleted and reported**, and counts for nothing. Every file chosen for restore is verified the same way first, and then **checked in full**, because it comes from outside: opened with `trusted_schema = OFF`, its migration record must be a prefix of this Chrono's migrations; a scratch copy in memory then migrates forward and must hold exactly the tables, indexes, triggers and views a fresh database has (a trigger or view smuggled in is refused); and every entry, pause, tag, running session, target override, day off and holiday must read back and pass the store rules. A file that fails is refused as not a Chrono database (the reason is logged). The history shows a check mark on verified snapshots (all that exist); the entry count is not shown (reading it would open every file). |
| D6 **!** | Restore | **Staged, applied at the next launch** (replacing a database under an open connection is unsafe). Restore (a history row, or "Restore from File…") → **verify** (D5) → an **alert** that says what happens → only on "Quit and Restore": a "Before restore" snapshot of the current data (if it fails, the restore stops and says so), the chosen file is copied to `Chrono/pending-restore.sqlite`, and Chrono quits at once. Cancel stages nothing. **What a restore replaces: everything in the database**, not only entries: the tags, the **running session** (the alert names it when one is running, and it is replaced), the schedule and workweek, target overrides, the holiday cache and `backup.policy`. At the next launch, **before the database is opened**, the pending file is verified again; the current `chrono.sqlite` (and its `-wal`/`-shm`) is **moved**, not deleted, to `Chrono/Replaced/`, and the pending file takes its place; an older schema then migrates forward as usual. If any step fails the current database stays untouched, the pending file is **renamed** to `Chrono/failed-restore-<UTC date>.sqlite` (so it isn't retried at every launch, and it never needs the `Replaced` folder to work) and a message appears on the screen. A file chosen with "Restore from File…" is read inside `startAccessingSecurityScopedResource()` and copied into the container at once. If it is in WAL mode its `-wal` is copied along when it can be read (outside the sandbox's reach it usually can't) and folded in, so the result is one file; a database whose WAL wasn't checkpointed and can't be read restores without it, or is refused when its main file holds nothing: use a snapshot or a SQLite export. If the restored database then fails to open (it passed the check, so this is a safety net), Chrono moves the previous database back from `Replaced/`, renames the restored file to `failed-restore-<UTC date>.sqlite`, opens the previous database and shows the message. The files moved to `Replaced/` share the pending file's date, so a retry after a crash mid-swap keeps them together. At every launch Chrono removes what an interrupted run left behind: `.partial` snapshot files and a stale `restore-candidate.sqlite`. `Replaced/` is never pruned, and each restore keeps a full copy there. A restored database brings back its running timer too, counting from when it started, which may be days ago: the alert says so when the backup holds one. Chrono never deletes your database. |
| D7 | Exports | Formats: **JSON, CSV, Markdown, SQLite**. Date range: All Time, Last 30 Days, This Quarter, Custom (two dates); entries that **start** in the range (the rule used everywhere). Includes: Tags & Projects, Session Notes, Break & Idle Logs (pauses), Days Off (on by default; the days marked as vacation, sick or time off in lieu, D8, D10; dimmed for CSV, whose rows are entries, with a note; the SQLite copy already holds them). The range filter for days off is the marker's own day. The running session is not exported (it is unfinished). SQLite exports a verified copy of the whole database, so the range and includes are dimmed for it, with a note. One file per export through the save panel (`.fileExporter`), so **no archive**: the button reads "Export…" instead of "Generate Export Archive". |
| D8 | JSON | `{"format": "chrono-export", "version": 1, "exportedAt", "range": {from,to}|null, "tags": [...], "entries": [...]}`. Entry: `id`, `title`, `startedAt`, `endedAt` (ISO 8601 UTC), `activeSeconds`, `tags` (ids, in order), `notes` and `pauses` [{`startedAt`,`endedAt`,`kind`}] only when included. Tag: `id`, `name`, `colorHex`, `sortOrder`, `isArchived`, and when set `shortCode`, `summary`, `kind`, `weeklyTargetSeconds`; the list is present only when "Tags & Projects" is on (entries then carry tag ids; without it, no tag fields at all). **Days off:** when the Days Off include is on, a `daysOff` list of `{"day": "2026-08-03", "kind": "vacation"}` (kinds `vacation`, `sick`, `timeOffInLieu`), only days inside the range, sorted by day; with it off there is no `daysOff` key. The key is new and optional, so the format stays `"version": 1`. Keys sorted, durations in whole seconds. Kept apart from `analytics`' `chrono-report`. **The export format is new and unapproved: please review it.** |
| D9 | CSV | RFC 4180, CRLF, a header row, fields with a comma, quote or line break quoted with doubled quotes. One row per entry: `id,title,date,started_at,ended_at,active_seconds` and, when included, `tags` (names joined with `;`), `notes`, `break_seconds`. Values are written as they are (no spreadsheet-formula escaping). |
| D10 | Markdown | One document, a section per day with entries, newest last: `## 2026-12-07 · Mon · 6h 30m`, then a line per entry `- 09:00–11:00 Title (2h 00m) #tag — notes`, and its pauses indented when included. Local time. A day with a marker names its kind last (`## 2026-08-03 · Mon · 2h 00m · Vacation`), and a marked day without entries still gets a section (`## 2026-08-04 · Tue · Vacation`); kinds read "Vacation", "Sick day", "Time off in lieu" whatever the Mac's language. |
| D11 | Not built | Encrypted Cloud Sync, End-to-End Encryption, Recovery Key, Local NAS / WebDAV and its Configure button (map interpretation 10); the design's "Total Size" is built, "Backup Destination Change…" is not (D1). |
| D12 **!** | Quit | In `applicationShouldTerminate` the snapshot runs on its own thread while the main thread waits at most 5 s, then Chrono quits (the checkpoint stays). The wait is a `DispatchSemaphore` (GCD: a **departure** from "structured concurrency only", needed because the hook is synchronous). **Not `.terminateLater`:** probed in the running app, the quit there was started from inside a main-actor job (the restore's confirm) and the reply, sent from a main-actor task, never came. Whether a ⌘Q quit would also hang was not tested; this way works for both. A failing or slow snapshot never blocks quitting; a snapshot cut off by the timeout leaves a `.partial` file that the listing ignores. The app does not opt into sudden termination (`NSSupportsSuddenTermination` is absent in the built Info.plist). |
| D13 | UI tests | An in-memory launch keeps its snapshots in a **temporary folder** emptied at every launch, so tests never read or write your real `Backups`, and never apply a pending restore. |
| D14 | Energy | The schedule is an async sleep to the next due time (injected for tests), never a repeating timer; nothing is scheduled for On Quit. |

## Domain and data

**`ChronoCore/Portability`** (pure, `Sendable`): `BackupFrequency`, `BackupPolicy` (frequency, keepLast, pruneAfterDays; `Codable`), `SnapshotKind`, `Snapshot` (file name, date, kind, size, entries), `SnapshotName` (make/parse), `BackupSchedule` (is a snapshot due, when is the next one), `RetentionRules` (which to remove), `ExportOptions` (format, range, includes), `ExportRange`, `ExportEncoder` (JSON, CSV, Markdown), `BackupStore` (protocol: list, create, verify, delete, prune, read a snapshot's bytes, a copy of the database's bytes, stage a restore, cancel a staged restore) with an in-memory fake.

**`ChronoData`**: `FileBackupStore` over `AppDatabase` and a folder (SQLite online backup, verification, retention deletions, staging), `PendingRestore.apply(at:)` (D6, called by `Startup` before the database is opened), `GRDBSettingsStore` holds `backup.policy`.

**`ChronoFeatures/Portability`**: `PortabilityViewModel` (policy, history, Run Backup Now, restore flow, export options, building the export), `BackupScheduler` (the loop of D3, started at launch from `App/`, independent of the screen), `PortabilityScreen` and its cards (Automated Local Backups, Portable Data Export, Snapshots History), previews in both themes.

**`App/`**: `Startup` applies a pending restore before opening the database and builds the backup store; `AppDelegate` starts the scheduler and handles D12.

No new package, no entitlement change, no migration.

## Implementation notes

- `FileBackupStore` is an actor; `BackupStore` has `snapshots`, `create`, `delete`, `contents(of:)`, `databaseCopy`, `prepareRestore`, `commitRestore`, `cancelRestore`, and `prune` as a shared extension. `InMemoryBackupStore` is the fake.
- The restore's candidate and pending files live beside `chrono.sqlite` (`restore-candidate.sqlite`, `pending-restore.sqlite`).
- The scheduler restarts under a new policy by observing the stored setting; a failing backup is retried after 15 minutes.
- Date range choices: Everything, Last 30 Days, This Quarter, Custom (the first is "Everything" because "All Time" collides with an existing catalog key).
- The UI flow is `PortabilityFlowTests` (⌘E, Run Backup Now, a row appears, SQLite explains itself, audit).

## Unverified

Most important first:

1. The apply step of a restore in the real app: relaunch, `PendingRestore.apply` at launch (tested on temporary folders only), the old database in `Replaced/`, the notice on the screen. Staging and quitting were probed (see 4).
2. The save panels (exports, Save a Copy…) and the restore file picker: nothing drives them.
3. On Quit in the real app with the on-disk database (probed with the in-memory store: confirm → stage → quit → quit snapshot → process exits by itself, `pending-restore.sqlite`, a `restore` and a `quit` snapshot in the folder). The scheduler was probed the same way: a daily snapshot appeared three seconds after launch.
4. How the screen looks with your own data and in a narrow window (drawn off-screen in both themes, viewed).

## Testing Strategy (additions)

| Level | Covers |
|---|---|
| Core rules | due/next for each frequency across midnight, DST and a missed day; retention by count and age with manual and restore kinds exempt, "all", ordering; snapshot name round trip and rejection of foreign names; export range boundaries (start-in rule, quarter, 30 days); JSON fields and omissions per include; CSV quoting (comma, quote, newline, unicode), header, CRLF; Markdown days, ordering, pauses |
| Data | on-disk and in-memory: a snapshot equals the source (entries, tags, pauses) and passes verification; a snapshot from a WAL database is one file and verifying it leaves no sidecar; a corrupt file, a non-database and a newer-schema file are refused, an older-schema file is accepted; a snapshot made while another connection writes is consistent; pruning deletes only what D4 says and never the newest verified snapshot; staging copies and cancelling removes; `PendingRestore.apply` replaces the database, moves the old one to `Replaced/`, leaves everything alone when the pending file is bad, and does nothing when there is none |
| View model | on fakes with a manual clock and sleeper: policy load, change and save; the scheduler makes a snapshot when due at launch, sleeps to the next due time, restarts on a policy change, stops when cancelled; run now; failure shown; restore flow (verify → alert → on confirm: safety snapshot → stage; cancel stages nothing; a failed safety snapshot stops it); export for each format, range and include |
| Rendering | the screen empty and with history, restore alert, failure, both themes |
| Performance | a snapshot of a database with 10,000 entries within 1 s; an export of 10,000 entries as JSON within 1 s |
| UI flow | **one new flow**: ⌘E, Run Backup Now, a history row appears, choose an export format, accessibility audit |

## Success Criteria

1. ⌘E shows the screen; the policy (frequency, retention, prune) is remembered.
2. Run Backup Now makes a verified "Manual" snapshot that appears in the history with its size; the total size is the sum.
3. A timed frequency makes a snapshot when due and never more than D3 allows; On Quit makes one at quit.
4. Retention follows D4; manual and "Before restore" snapshots stay.
5. A snapshot that fails verification is deleted and reported; a file from a newer Chrono or a non-database is refused for restore.
6. Restore replaces the data at the next launch, after a "Before restore" snapshot, keeping the old database in `Replaced/`; a failed restore leaves the current data untouched and says so.
7. Each export format writes what D7–D10 describe for each range and include (a JSON export of August with Days Off on lists the 10 vacation days in order and none outside August; with it off, no `daysOff` key; the Markdown headings show "Vacation"; the CSV is unchanged), and the SQLite copy opens and passes verification.
8. A snapshot of 10,000 entries within 1 s and a JSON export within 1 s.
9. `make check-task` green; `ChronoCore` and `ChronoData` coverage ≥ 95%, view-model files ≥ 90%; catalog, typed identifiers, previews and rendering in both themes; no new boundary or floor finding.

## Open Questions

None.
