import ChronoCore
import Foundation

/// A one-click entry (spec timeline D17).
public struct QuickPreset: Equatable, Identifiable, Sendable {
    public let title: String
    public let length: Duration

    public var id: String { title }

    /// The design's four; their lengths are `TimelineLimits.presetLengths`.
    public static var all: [QuickPreset] {
        let titles = [
            TimelineStrings.presetReview, TimelineStrings.presetAudit, TimelineStrings.presetSync,
            TimelineStrings.presetDocs,
        ]
        return zip(titles, TimelineLimits.presetLengths).map { QuickPreset(title: $0, length: $1) }
    }
}

/// What the timeline changes: new, edited, duplicated and deleted entries, presets and day targets. A file ending
/// in `ViewModel.swift`, so the view-model rules and coverage gate apply to it.
extension TimelineViewModel {
    public var isEditorOpen: Bool { editor != nil }

    /// A day that hasn't begun can't take an entry.
    public var canAddEntry: Bool { selectedDay <= today }

    /// "Add Entry": on the selected day, ending now today, else where a preset of that length would go (D8).
    public func presentNewEntry() {
        guard canAddEntry else { return }
        let length = Duration.minutes(TrackerLimits.manualEntryMinutes)
        if selectedDay == today {
            let span = ManualEntry.defaultSpan(at: time.now, calendar: calendar)
            open(.newEntry, prefill: EntryPrefill(span: DateInterval(start: span.start, end: span.end)))
        } else if let span = placement(on: selectedDay, length: length) {
            open(.newEntry, prefill: EntryPrefill(span: span))
        }
    }

    /// The span a drag from one hour of `day` to another stands for, or `nil` if none of it is past.
    public func draggedSpan(on day: DayKey, from: Double, to: Double) -> DateInterval? {
        EntryPlacement.dragged(
            on: day, from: from, to: to, stepMinutes: zoomStep, at: time.now, calendar: calendar)
    }

    /// Releasing a drag opens the sheet; nothing is created yet (D8).
    public func endDrag(on day: DayKey, from: Double, to: Double) {
        guard let span = draggedSpan(on: day, from: from, to: to) else { return }
        select(day: day)
        open(.newEntry, prefill: EntryPrefill(span: span))
    }

    public func edit(_ row: LogRow) {
        switch row {
        case .entry(let entry): open(.entry(entry))
        case .session(let session): open(.session(session))
        }
    }

    public func duplicate(_ entry: TimeEntry) {
        guard let span = EntryPlacement.duplicate(of: entry, at: time.now, calendar: calendar) else { return }
        open(
            .newEntry,
            prefill: EntryPrefill(span: span, title: entry.title, tagIDs: entry.tagIDs, notes: entry.notes ?? ""))
    }

    /// An open sheet stays: replacing it would drop what was typed.
    private func open(_ mode: EntryEditorViewModel.Mode, prefill: EntryPrefill? = nil) {
        guard editor == nil else { return }
        editor = EntryEditorViewModel(
            mode: mode, context: .init(stores: stores, timer: timer, time: time, calendar: calendar), prefill: prefill)
    }

    public func requestDelete(_ entry: TimeEntry) {
        pendingDeletion = entry
    }

    /// The sheet has gone: a delete asked for inside it is confirmed now.
    public func editorDismissed() {
        guard let entry = deletionAfterSheet else { return }
        deletionAfterSheet = nil
        requestDelete(entry)
    }

    public func delete(_ entry: TimeEntry) async {
        pendingDeletion = nil
        do {
            try await stores.entries.delete(id: entry.id)
            if selection == .entry(entry.id) { selection = nil }
        } catch {
            failure = TrackerStrings.deleteFailed(ErrorStrings.reason(error))
            LogCategory.timeline.logger.error("Delete failed: \(String(describing: error), privacy: .private)")
        }
    }

    private func placement(on day: DayKey, length: Duration) -> DateInterval? {
        let context = EntryPlacement.DayContext(entries: entries, coreStart: coreStart)
        return EntryPlacement.preset(on: day, length: length, context: context, at: time.now, calendar: calendar)
    }

    /// Creates the preset's entry on the selected day at once and selects it (D17).
    public func apply(_ preset: QuickPreset) async {
        // A second click before the first entry is stored would be placed on the same free time.
        guard !isApplyingPreset, let span = placement(on: selectedDay, length: preset.length) else { return }
        isApplyingPreset = true
        defer { isApplyingPreset = false }
        let entry = ManualEntry.entry(
            title: preset.title, startedAt: span.start, endedAt: span.end, tagIDs: [], notes: nil)
        do {
            try await stores.entries.insertMakingRoom(entry)
            selection = .entry(entry.id)
        } catch {
            failure = TrackerStrings.saveFailed(ErrorStrings.reason(error))
            LogCategory.timeline.logger.error("Preset failed: \(String(describing: error), privacy: .private)")
        }
    }

    /// Moves a day's target by `steps` of 15 minutes, within what an override allows (D16).
    public func adjustTarget(on day: DayKey, by steps: Int) async {
        let wanted = target(on: day) + TimelineLimits.targetStep * steps
        let limits = ScheduleLimits.targetOverride
        let clamped = min(max(wanted, limits.lowerBound), limits.upperBound)
        guard clamped != target(on: day) else { return }
        await setOverride(clamped, on: day)
    }

    public func resetTarget(on day: DayKey) async {
        await setOverride(nil, on: day)
    }

    private func setOverride(_ value: Duration?, on day: DayKey) async {
        // Shown at once, so a second press starts from the first one's value.
        let previous = overrides[day]
        overrides[day] = value
        pinned[day] = value
        do {
            try await stores.targetOverrides.setOverride(value, for: day)
            // After a reset, show the planned target at once rather than the old override until the store reports.
            if value == nil { pinned[day] = try? await targetService.target(on: day) }  // best-effort: else it waits
        } catch {
            // The store didn't change: show what it holds again.
            overrides[day] = previous
            pinned[day] = nil
            failure = TimelineStrings.targetFailed(ErrorStrings.reason(error))
            LogCategory.timeline.logger.error("Override failed: \(String(describing: error), privacy: .private)")
        }
    }
}
