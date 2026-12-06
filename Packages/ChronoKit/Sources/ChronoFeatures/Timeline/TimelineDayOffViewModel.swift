import ChronoCore
import Foundation

/// A day off asked for on a day that has entries; it waits for a yes (spec schedule D30).
public struct PendingDayOff: Equatable, Sendable {
    public let kind: DayOffKind
    public let day: DayKey
    public let entryCount: Int
}

/// Marking and unmarking days off from the timeline (spec schedule D30). A file ending in `ViewModel.swift`, so the
/// view-model rules and coverage gate apply to it.
extension TimelineViewModel {
    /// A day can take a marker when it has one already (to change or remove it), or when it expects something.
    public func canMarkDayOff(on day: DayKey) -> Bool {
        dayOff(on: day) != nil || target(on: day) > .zero
    }

    /// Entries and the running session that started on `day`.
    public func entryCount(on day: DayKey) -> Int {
        rows.filter { DayKey($0.startedAt, calendar: calendar) == day }.count
    }

    /// Marks the selected day. A day with entries asks first through `pendingDayOff`.
    public func markDayOff(_ kind: DayOffKind, on day: DayKey) async {
        guard canMarkDayOff(on: day), dayOff(on: day) != kind else { return }
        let count = entryCount(on: day)
        guard count == 0 else {
            pendingDayOff = PendingDayOff(kind: kind, day: day, entryCount: count)
            return
        }
        await write(kind, on: day)
    }

    /// The yes to `pendingDayOff`.
    public func confirmDayOff() async {
        guard let pending = pendingDayOff else { return }
        pendingDayOff = nil
        await write(pending.kind, on: pending.day)
    }

    /// Remove never asks.
    public func removeDayOff(on day: DayKey) async {
        guard dayOff(on: day) != nil else { return }
        await write(nil, on: day)
    }

    private func write(_ kind: DayOffKind?, on day: DayKey) async {
        do {
            try await stores.daysOff.setDaysOff(kind, for: [day])
        } catch {
            failure = TimelineStrings.dayOffFailed(ErrorStrings.reason(error))
            LogCategory.timeline.logger.error("Day off failed: \(String(describing: error), privacy: .private)")
        }
    }
}
