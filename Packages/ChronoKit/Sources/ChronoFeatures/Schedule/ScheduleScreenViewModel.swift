import ChronoCore
import Foundation
import Observation

/// The Schedule & Workweek screen (spec schedule D1): it edits a draft, and Save writes it in one write. The
/// composition root keeps it for the app's lifetime, so unsaved edits survive leaving the screen.
@MainActor
@Observable
public final class ScheduleScreenViewModel {
    /// What the screen shows and edits.
    public var draft = ScheduleDefaults.settings {
        didSet { if draft.overtimeSeed != oldValue.overtimeSeed, !isTypingSeed { syncSeedText() } }
    }
    /// What is stored (the defaults while nothing is).
    public private(set) var saved = ScheduleDefaults.settings
    /// The stored value couldn't be used; saving replaces it.
    public private(set) var isStoredUnreadable = false
    /// A failed save, shown as an alert.
    public var saveFailure: String?
    public private(set) var authorization = ReminderAuthorization.notDetermined
    /// The Statutory Holidays card.
    public let holidays: HolidaysViewModel
    /// The overtime balance behind the Overtime card.
    public let overtime: OvertimeViewModel
    /// The Days Off card (spec schedule D30).
    public let daysOff: DaysOffViewModel
    /// What is typed in the existing-overtime field; `overtimeSeedIsInvalid` while it isn't a time.
    public var overtimeSeedText = "" {
        didSet { if !isSyncingSeedText { applySeedText() } }
    }
    public private(set) var overtimeSeedIsInvalid = false
    private var isSyncingSeedText = false
    private var isTypingSeed = false

    private let stores: Stores
    private let reminders: any ReminderCenter
    private let time: any TimeSource
    private let notificationsAllowed: @MainActor () async -> Void
    let calendar: Calendar

    /// `notificationsAllowed` runs when permission arrives, so the reminders planned without it are planned again.
    public init(
        stores: Stores, sync: HolidaySync, reminders: any ReminderCenter, time: any TimeSource, calendar: Calendar,
        notificationsAllowed: @escaping @MainActor () async -> Void = {}
    ) {
        self.notificationsAllowed = notificationsAllowed
        self.stores = stores
        self.reminders = reminders
        self.time = time
        self.calendar = calendar
        holidays = HolidaysViewModel(stores: stores, sync: sync, time: time, calendar: calendar)
        let targets = DailyTargetService(stores: stores, calendar: calendar)
        overtime = OvertimeViewModel(stores: stores, targets: targets, calendar: calendar)
        daysOff = DaysOffViewModel(stores: stores, targets: targets, time: time, calendar: calendar)
    }

    // MARK: What is shown

    public var hasUnsavedChanges: Bool { draft != saved }

    /// The first rule the draft breaks.
    public var issue: ScheduleValidationError? {
        do {
            _ = try draft.validated()
            return nil
        } catch {
            return error
        }
    }

    public var canSave: Bool {
        (hasUnsavedChanges || isStoredUnreadable) && issue == nil && !overtimeSeedIsInvalid
    }

    /// The balance with the draft's seed, so typing shows its effect before Save (D25).
    public var overtimeTotal: Duration { overtime.accrued + draft.overtimeSeed }

    /// The weekdays in the calendar's order (D2).
    public var weekdays: [Weekday] { Weekday.ordered(firstWeekday: calendar.firstWeekday) }

    public var dailyHours: [Weekday: Duration] { draft.dailyHours(firstWeekday: calendar.firstWeekday) }

    /// "5 days · 8.0h/day avg", or in Flexible how far the days are from the weekly target (D3).
    public func daysSummary(locale: Locale) -> String {
        if case .flexible(let days) = draft.distribution, case .flexibleSumMismatch(let difference) = issue {
            let sum = days.values.reduce(.zero, +)
            return ScheduleStrings.flexibleSum(sum, of: draft.weeklyTarget, difference: difference, locale: locale)
        }
        let average = WorkweekRules.averageDay(of: draft)
        return ScheduleStrings.daysSummary(draft.activeDays.count, average: average, locale: locale)
    }

    /// The tiles preview the draft, with whatever holidays are cached for its region.
    public var capacity: CapacitySummary {
        CapacitySummary.make(
            settings: draft, holidays: holidays.applicable(in: draft.holidays.region),
            today: DayKey(time.now, calendar: calendar), calendar: calendar)
    }

    /// D14: notifications were refused while the draft wants them.
    public var showsPermissionRow: Bool { draft.automation.isEnabled && authorization == .denied }

    /// D14: say beside Save that macOS is about to ask.
    public var announcesPermissionRequest: Bool {
        draft.automation.isEnabled && authorization == .notDetermined && canSave
    }

    // MARK: Following the stores

    /// Follows the stored schedule until cancelled; called from the view's `.task`.
    public func run() async {
        async let holidayStatus: Void = holidays.run()
        async let balance: Void = overtime.follow(today: DayKey(time.now, calendar: calendar))
        async let marked: Void = daysOff.run()
        await refreshAuthorization()
        for await loaded in ScheduleRepository.observe(stores.settings) {
            apply(loaded)
        }
        await holidayStatus
        await balance
        await marked
    }

    public func refreshAuthorization() async {
        await setAuthorization(await reminders.authorization())
    }

    private func setAuthorization(_ new: ReminderAuthorization) async {
        let arrived = new == .authorized && authorization != .authorized
        authorization = new
        if arrived { await notificationsAllowed() }
    }

    private func apply(_ loaded: LoadedSchedule) {
        if !hasUnsavedChanges { draft = loaded.settings }
        saved = loaded.settings
        isStoredUnreadable = loaded.isUnreadable
    }

    // MARK: Actions

    /// Writes the draft. Then, only after a user's Save: asks for notifications when automation is on (D14) and
    /// downloads the holidays of the saved country if choosing it didn't (D17 b).
    public func save() async {
        guard canSave else { return }
        let settings = draft
        do {
            try await ScheduleRepository.save(settings, to: stores.settings)
        } catch {
            saveFailure = ScheduleStrings.saveFailed(ErrorStrings.reason(error))
            LogCategory.schedule.logger.error("Saving failed: \(String(describing: error), privacy: .private)")
            return
        }
        saved = settings
        isStoredUnreadable = false
        async let fetched: Void = fetchHolidays(of: settings.holidays.region?.countryCode)
        if settings.automation.isEnabled {
            await setAuthorization(await reminders.requestAuthorization())
            let result = String(describing: authorization)
            LogCategory.schedule.logger.notice("Notification permission: \(result, privacy: .public)")
        }
        await fetched
    }

    private func fetchHolidays(of country: String?) async {
        guard let country else { return }
        await holidays.downloadIfMissing(countryCode: country)
    }

    private var locale: Locale { calendar.locale ?? .autoupdatingCurrent }

    /// The field's text became the draft's seed, if it reads as a time.
    private func applySeedText() {
        guard let seed = OvertimeSeedText.duration(overtimeSeedText, locale: locale) else {
            overtimeSeedIsInvalid = true
            return
        }
        overtimeSeedIsInvalid = false
        guard seed != draft.overtimeSeed else { return }
        // The text stays as typed: only a change from elsewhere rewrites it.
        isTypingSeed = true
        defer { isTypingSeed = false }
        draft.overtimeSeed = seed
    }

    /// The draft changed under the field (reset, or a newly stored value): the field shows it.
    private func syncSeedText() {
        isSyncingSeedText = true
        defer { isSyncingSeedText = false }
        overtimeSeedText = OvertimeSeedText.text(draft.overtimeSeed)
        overtimeSeedIsInvalid = false
    }

    /// Fills the draft with the defaults; nothing is written until Save.
    public func resetDefaults() {
        draft = ScheduleDefaults.settings
        LogCategory.schedule.logger.notice("Draft reset to the defaults")
    }

    /// Choosing another country drops the region; `nil` turns holidays off.
    public func selectCountry(_ countryCode: String?) {
        guard countryCode != draft.holidays.region?.countryCode else { return }
        draft.holidays.region = countryCode.map { HolidayRegion(countryCode: $0) }
    }

    /// `selectCountry`, then downloads the new country's holidays so its regions can be chosen before Save (D17 e).
    public func chooseCountry(_ countryCode: String?) async {
        selectCountry(countryCode)
        guard let countryCode, countryCode == draft.holidays.region?.countryCode else { return }
        await holidays.downloadIfMissing(countryCode: countryCode)
    }

    public func selectSubdivision(_ code: String?) {
        draft.holidays.region?.subdivisionCode = code
    }
}
