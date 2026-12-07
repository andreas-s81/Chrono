import ChronoCore
import Foundation
import Observation

/// The overtime balance (spec schedule D25): the saved seed plus logged minus target for every day from the first
/// entry through yesterday. It never fetches; targets come from `DailyTargetService`.
@MainActor
@Observable
public final class OvertimeViewModel {
    /// Logged minus target over the counted days, without the seed.
    public private(set) var accrued = Duration.zero
    /// The saved seed.
    public private(set) var seed = Duration.zero
    /// The first balance has been worked out.
    public private(set) var isLoaded = false
    /// The days the balance counts: from the first entry's day through yesterday; `nil` before that.
    public private(set) var counted: ClosedRange<DayKey>?
    /// Each counted day's logged time and target, and the last `monthCount` months (spec analytics D21–D25). Only
    /// worked out when `monthCount` is above zero: the footer and the Schedule screen need the total alone.
    public private(set) var tallies: [DayKey: OvertimeTally] = [:]
    public private(set) var breakdown = OvertimeBreakdown.empty

    private var entries: [TimeEntry] = []
    private var today: DayKey?
    private var targetValues: [DayKey: Duration]?
    private var targetFollow: Task<Void, Never>?

    private let stores: Stores
    private let targets: DailyTargetService
    private let calendar: Calendar
    private let monthCount: Int

    public init(stores: Stores, targets: DailyTargetService, calendar: Calendar, monthCount: Int = 0) {
        self.stores = stores
        self.targets = targets
        self.calendar = calendar
        self.monthCount = monthCount
    }

    public var total: Duration { accrued + seed }

    /// What the analytics card and report show (spec analytics D20–D25).
    public var report: OvertimeReport {
        OvertimeReport(
            total: total, seed: seed, breakdown: breakdown, through: counted?.upperBound, tallies: tallies)
    }

    /// Follows today's balance until cancelled, moving on at every day change. The app runs its one balance this way;
    /// the sidebar footer, the Schedule screen and Analytics read it (spec schedule D25, analytics D20).
    public func run(days: any DayChangeSource, time: any TimeSource) async {
        let calendar = calendar
        await days.restartingEachDay { [weak self] in await self?.follow(today: DayKey(time.now, calendar: calendar)) }
    }

    /// Follows the entries, the schedule and the targets until cancelled; `today` is the day the balance runs up to.
    public func follow(today: DayKey) async {
        self.today = today
        async let seeds: Void = followSeed()
        async let log: Void = followEntries(today: today)
        _ = await (seeds, log)
    }

    private func followSeed() async {
        for await loaded in ScheduleRepository.observe(stores.settings) { seed = loaded.settings.overtimeSeed }
    }

    private func followEntries(today: DayKey) async {
        defer { targetFollow?.cancel() }
        let everything = DateInterval(start: .distantPast, end: .distantFuture)
        do {
            for try await all in stores.entries.observeEntries(overlapping: everything) {
                entries = all
                let days = OvertimeRules.days(entries: all, today: today, calendar: calendar)
                if days != counted { follow(targetsOf: days) }
                recompute()
            }
        } catch {
            LogCategory.schedule.logger.error("Overtime: \(String(describing: error), privacy: .private)")
        }
    }

    private func follow(targetsOf days: ClosedRange<DayKey>?) {
        targetFollow?.cancel()
        counted = days
        targetValues = nil
        guard let days else { return }
        let values = targets.observeTargets(in: days)
        targetFollow = Task {
            do {
                for try await new in values where counted == days {
                    targetValues = new
                    recompute()
                }
            } catch {
                LogCategory.schedule.logger.error("Overtime targets: \(String(describing: error), privacy: .private)")
            }
        }
    }

    private func recompute() {
        guard let counted else {
            accrued = .zero
            split([:])
            isLoaded = true
            return
        }
        guard let targetValues else { return }
        accrued = OvertimeRules.accrued(entries: entries, targets: targetValues, days: counted, calendar: calendar)
        if monthCount > 0 {
            split(OvertimeRules.tallies(entries: entries, targets: targetValues, days: counted, calendar: calendar))
        }
        isLoaded = true
    }

    private func split(_ days: [DayKey: OvertimeTally]) {
        guard monthCount > 0, let today else { return }
        tallies = days
        breakdown = OvertimeRules.months(tallies: days, today: today, count: monthCount, calendar: calendar)
    }
}
