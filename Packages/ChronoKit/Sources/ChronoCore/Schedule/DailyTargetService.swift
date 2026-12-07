import Foundation

/// The one public way to ask for a target (spec schedule "Services"). It combines the saved settings, the overrides
/// and the cached holidays, and never fetches.
public actor DailyTargetService {
    let stores: Stores
    let calendar: Calendar
    private let logger = LogCategory.schedule.logger

    public init(stores: Stores, calendar: Calendar) {
        self.stores = stores
        self.calendar = calendar
    }

    public func target(on day: DayKey) async throws -> Duration {
        try await targets(in: day...day)[day] ?? .zero
    }

    /// The target, marker and holiday flag of `day` (spec schedule D29).
    public func status(on day: DayKey) async throws -> DayStatus {
        try await statuses(in: day...day)[day] ?? DayStatus(target: .zero)
    }

    /// Every day's target in `range`.
    public func targets(in range: ClosedRange<DayKey>) async throws -> [DayKey: Duration] {
        try await statuses(in: range).mapValues(\.target)
    }

    /// Every day's status in `range`, holiday names included: one call for a week, a month or a year (spec schedule
    /// D29).
    public func statuses(in range: ClosedRange<DayKey>) async throws -> [DayKey: DayStatus] {
        let settings = await ScheduleRepository.load(from: stores.settings).settings
        async let holidays = applicableHolidays(in: range, settings: settings)
        async let overrides = stores.targetOverrides.overrides(in: range)
        async let daysOff = stores.daysOff.daysOff(in: range)
        let names = Dictionary(grouping: try await holidays, by: \.day).mapValues {
            $0.map(\.name).joined(separator: " · ")
        }
        let adjustments = TargetAdjustments(
            holidays: Set(names.keys), overrides: try await overrides, daysOff: try await daysOff)
        var result: [DayKey: DayStatus] = [:]
        for current in range.days {
            var status = DailyTarget.status(
                on: current, settings: settings, adjustments: adjustments, firstWeekday: calendar.firstWeekday)
            status.holidayName = names[current]
            result[current] = status
        }
        return result
    }

    /// The sum of the targets of the calendar week containing `date`.
    public func weeklyTarget(containing date: Date) async throws -> Duration {
        let week = DailyTarget.week(containing: date, calendar: calendar)
        guard let first = week.first, let last = week.last else { return .zero }
        return try await targets(in: first...last).values.reduce(.zero, +)
    }

    /// The targets of `range` now, then whenever a save, an override, a day off or a holiday fetch changes them.
    public nonisolated func observeTargets(in range: ClosedRange<DayKey>)
        -> AsyncThrowingStream<[DayKey: Duration], any Error>
    {
        observe(in: range) { service in try await service.targets(in: range) }
    }

    /// The statuses of `range` now, then whenever anything that decides them changes.
    public nonisolated func observeStatuses(in range: ClosedRange<DayKey>)
        -> AsyncThrowingStream<[DayKey: DayStatus], any Error>
    {
        observe(in: range) { service in try await service.statuses(in: range) }
    }

    private nonisolated func observe<Value: Sendable & Equatable>(
        in range: ClosedRange<DayKey>, compute: @escaping @Sendable (DailyTargetService) async throws -> Value
    ) -> AsyncThrowingStream<Value, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                var last: Value?
                do {
                    for await _ in changes(in: range) {
                        let value = try await compute(self)
                        if value != last { continuation.yield(value) }
                        last = value
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func holidays(in range: ClosedRange<DayKey>, settings: ScheduleSettings) async throws -> Set<DayKey> {
        Set(try await applicableHolidays(in: range, settings: settings).map(\.day))
    }

    /// The cached holidays of the chosen region in `range`.
    private func applicableHolidays(
        in range: ClosedRange<DayKey>, settings: ScheduleSettings
    ) async throws -> [PublicHoliday] {
        guard let region = settings.holidays.region else { return [] }
        let cached = try await stores.holidays.holidays(
            countryCode: region.countryCode, years: range.lowerBound.year...range.upperBound.year)
        return HolidayRules.applicable(cached, in: region).filter { range.contains($0.day) }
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
                            (code, Self.signal(continuation) { stores.holidays.observeHolidays(countryCode: code) })
                        }
                    }
                    continuation.yield()
                }
                watched?.task.cancel()
            }
            let overrides = Self.signal(continuation) { stores.targetOverrides.observeOverrides(in: range) }
            let daysOff = Self.signal(continuation) { stores.daysOff.observeDaysOff(in: range) }
            continuation.onTermination = { _ in
                schedule.cancel()
                overrides.cancel()
                daysOff.cancel()
            }
        }
    }

    /// Signals on every value of `observe()`, which starts again after a failure.
    private static func signal<Value: Sendable>(
        _ continuation: AsyncStream<Void>.Continuation,
        observe: @escaping @Sendable () -> AsyncThrowingStream<Value, any Error>
    ) -> Task<Void, Never> {
        let first = observe()
        return Task {
            await Resubscription.follow(
                observe, first: first,
                failed: {
                    LogCategory.schedule.logger.error(
                        "Watching targets failed: \(String(describing: $0), privacy: .private)")
                },
                apply: { _ in continuation.yield() })
        }
    }
}
