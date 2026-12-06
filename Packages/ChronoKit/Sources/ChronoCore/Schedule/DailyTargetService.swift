import Foundation

/// The one public way to ask for a target (spec schedule "Services"). It combines the saved settings, the overrides
/// and the cached holidays, and never fetches.
public actor DailyTargetService {
    private let stores: Stores
    private let calendar: Calendar
    private let logger = LogCategory.schedule.logger

    public init(stores: Stores, calendar: Calendar) {
        self.stores = stores
        self.calendar = calendar
    }

    public func target(on day: DayKey) async throws -> Duration {
        try await targets(in: day...day)[day] ?? .zero
    }

    /// Every day's target in `range`.
    public func targets(in range: ClosedRange<DayKey>) async throws -> [DayKey: Duration] {
        let settings = await ScheduleRepository.load(from: stores.settings).settings
        let adjustments = TargetAdjustments(
            holidays: try await holidays(in: range, settings: settings),
            overrides: try await stores.targetOverrides.overrides(in: range))
        var result: [DayKey: Duration] = [:]
        var day: DayKey? = range.lowerBound
        while let current = day, current <= range.upperBound {
            result[current] = DailyTarget.target(
                on: current, settings: settings, adjustments: adjustments, firstWeekday: calendar.firstWeekday)
            day = current.adding(days: 1)
        }
        return result
    }

    /// The sum of the targets of the calendar week containing `date`.
    public func weeklyTarget(containing date: Date) async throws -> Duration {
        let week = DailyTarget.week(containing: date, calendar: calendar)
        guard let first = week.first, let last = week.last else { return .zero }
        return try await targets(in: first...last).values.reduce(.zero, +)
    }

    /// The targets of `range` now, then whenever a save, an override or a holiday fetch changes them.
    public nonisolated func observeTargets(in range: ClosedRange<DayKey>)
        -> AsyncThrowingStream<[DayKey: Duration], any Error>
    {
        AsyncThrowingStream { continuation in
            let task = Task {
                var last: [DayKey: Duration]?
                do {
                    for await _ in changes(in: range) {
                        let targets = try await targets(in: range)
                        if targets != last { continuation.yield(targets) }
                        last = targets
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func holidays(in range: ClosedRange<DayKey>, settings: ScheduleSettings) async throws -> Set<DayKey> {
        guard let region = settings.holidays.region else { return [] }
        let cached = try await stores.holidays.holidays(
            countryCode: region.countryCode, years: range.lowerBound.year...range.upperBound.year)
        return Set(HolidayRules.applicable(cached, in: region).map(\.day))
    }

    /// One signal for every change that may move a target in `range`.
    private nonisolated func changes(in range: ClosedRange<DayKey>) -> AsyncStream<Void> {
        let stores = stores
        return AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let schedule = Task {
                var watched: (country: String, task: Task<Void, Never>)?
                for await loaded in ScheduleRepository.observe(stores.settings) {
                    let country = loaded.settings.holidays.region?.countryCode
                    if country != watched?.country {
                        watched?.task.cancel()
                        watched = country.map { code in
                            (code, Self.signal(continuation, for: stores.holidays.observeHolidays(countryCode: code)))
                        }
                    }
                    continuation.yield()
                }
                watched?.task.cancel()
            }
            let overrides = Self.signal(continuation, for: stores.targetOverrides.observeOverrides(in: range))
            continuation.onTermination = { _ in
                schedule.cancel()
                overrides.cancel()
            }
        }
    }

    private static func signal<Value: Sendable>(
        _ continuation: AsyncStream<Void>.Continuation, for values: AsyncThrowingStream<Value, any Error>
    ) -> Task<Void, Never> {
        Task {
            do {
                for try await _ in values { continuation.yield() }
            } catch {
                LogCategory.schedule.logger.error(
                    "Watching targets failed: \(String(describing: error), privacy: .private)")
            }
        }
    }
}
