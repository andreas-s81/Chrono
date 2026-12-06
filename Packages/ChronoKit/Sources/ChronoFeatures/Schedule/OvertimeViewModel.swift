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

    private var entries: [TimeEntry] = []
    private var counted: ClosedRange<DayKey>?
    private var targetValues: [DayKey: Duration]?
    private var targetFollow: Task<Void, Never>?

    private let stores: Stores
    private let targets: DailyTargetService
    private let calendar: Calendar

    public init(stores: Stores, targets: DailyTargetService, calendar: Calendar) {
        self.stores = stores
        self.targets = targets
        self.calendar = calendar
    }

    public var total: Duration { accrued + seed }

    /// Follows the entries, the schedule and the targets until cancelled; `today` is the day the balance runs up to.
    public func follow(today: DayKey) async {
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
            isLoaded = true
            return
        }
        guard let targetValues else { return }
        accrued = OvertimeRules.accrued(entries: entries, targets: targetValues, days: counted, calendar: calendar)
        isLoaded = true
    }
}
