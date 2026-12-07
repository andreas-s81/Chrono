import ChronoCore
import Foundation
import Observation

/// The Settings screen (spec schedule D1): every change applies at once, as one write of the stored value with that
/// change. The workweek and the lunch rule are edited in dialogs (`WorkweekEditor`, `LunchEditor`) that store their
/// copy with Apply. The composition root keeps the model for the app's lifetime, so the chosen tab survives.
@MainActor
@Observable
public final class ScheduleScreenViewModel {
    /// The text fields that store on Return or when they lose focus (D1).
    public enum Field: Sendable, Equatable {
        case overtimeSeed, defaultTitle
    }

    /// What is stored (the defaults while nothing is, or while it can't be read). A change shows here at once.
    public private(set) var settings = ScheduleDefaults.settings
    /// The stored value couldn't be used; the first change replaces it.
    public private(set) var isStoredUnreadable = false
    /// A failed instant change, shown as an alert.
    public var failure: String?
    /// The tab shown; kept here so it survives leaving the screen.
    public var tab = SettingsTab.workweek
    public private(set) var authorization = ReminderAuthorization.notDetermined
    /// The Statutory Holidays card.
    public let holidays: HolidaysViewModel
    /// The app's overtime balance, behind the Overtime card.
    public let overtime: OvertimeViewModel
    /// The Workweek Schedule dialog while it is open (D32).
    public var workweekEditor: WorkweekEditor?
    /// The Lunch Deduction dialog while it is open (D33).
    public var lunchEditor: LunchEditor?
    /// What is typed in the existing-overtime field; stored by `commit(.overtimeSeed)`.
    public var overtimeSeedText = ""
    /// What is typed in the default-title field; stored by `commit(.defaultTitle)`.
    public var defaultTitleText = "" {
        didSet {
            if defaultTitleText.count > TimeEntry.maximumTitleLength {
                defaultTitleText = String(defaultTitleText.prefix(TimeEntry.maximumTitleLength))
            }
        }
    }
    /// The field being typed in, which a stored change leaves alone.
    public var editingField: Field?

    private let stores: Stores
    private let access: NotificationAccess
    private let time: any TimeSource
    let calendar: Calendar
    /// The write before the newest one: writes run one after another, so each starts from the one before (D1).
    private var lastWrite: Task<Void, Never>?

    /// `access` is the app's one notification permission, shared with the Nudges card and the automations;
    /// `overtime` its one balance, followed by the app.
    public init(
        stores: Stores, sync: HolidaySync, access: NotificationAccess, overtime: OvertimeViewModel,
        time: any TimeSource, calendar: Calendar
    ) {
        self.stores = stores
        self.access = access
        self.time = time
        self.calendar = calendar
        holidays = HolidaysViewModel(stores: stores, sync: sync, time: time, calendar: calendar)
        self.overtime = overtime
        syncFields()
    }

    // MARK: What is shown

    /// A dialog is open, which holds the window (D1).
    public var isDialogOpen: Bool { workweekEditor != nil || lunchEditor != nil }

    /// Text in the overtime field that isn't a time: the card shows a hint and nothing is stored.
    public var overtimeSeedIsInvalid: Bool { OvertimeSeedText.duration(overtimeSeedText, locale: locale) == nil }

    /// The balance with the stored seed (D25).
    public var overtimeTotal: Duration { overtime.accrued + settings.overtimeSeed }

    /// The weekdays in the calendar's order (D2).
    public var weekdays: [Weekday] { Weekday.ordered(firstWeekday: calendar.firstWeekday) }

    /// The stored hours of every weekday.
    public var dailyHours: [Weekday: Duration] { settings.dailyHours(firstWeekday: calendar.firstWeekday) }

    /// The Workweek card's line: "Mon–Fri · 40.0h/week (8.0h/day even) · Core 09:00–17:30" (D32).
    public func workweekLine(locale: Locale) -> String {
        let days = activeDayList
        let weekly = ScheduleStrings.decimal(settings.weeklyTarget, locale: locale)
        let core = SharedStrings.span(
            TimeOfDayFormat.text(settings.coreWindow.start, calendar: calendar, locale: locale),
            TimeOfDayFormat.text(settings.coreWindow.end, calendar: calendar, locale: locale))
        guard !settings.isFlexible else {
            return ScheduleStrings.flexibleWorkweekLine(days: days, weekly: weekly, core: core)
        }
        let daily = ScheduleStrings.decimal(WorkweekRules.averageDay(of: settings), locale: locale)
        return ScheduleStrings.workweekLine(days: days, weekly: weekly, daily: daily, core: core)
    }

    /// "Mon–Fri" for days in a row, else "Mon, Wed, Fri".
    private var activeDayList: String {
        let positions = weekdays.indices.filter { settings.activeDays.contains(weekdays[$0]) }
        let names = positions.map { calendar.shortStandaloneWeekdaySymbols[weekdays[$0].rawValue - 1] }
        let isRun = zip(positions, positions.dropFirst()).allSatisfy { $1 == $0 + 1 }
        guard isRun, names.count > 1, let first = names.first, let last = names.last else {
            return names.formatted(.list(type: .and, width: .narrow))
        }
        return ScheduleStrings.dayRun(first, last)
    }

    /// The strip's figures, with whatever holidays are cached for the stored region.
    public var capacity: CapacitySummary {
        CapacitySummary.make(
            settings: settings, holidays: holidays.applicable(in: settings.holidays.region),
            today: DayKey(time.now, calendar: calendar), calendar: calendar)
    }

    /// D14: notifications were refused while automation wants them.
    public var showsPermissionRow: Bool { settings.automation.isEnabled && authorization == .denied }

    // MARK: Following the stores

    /// Follows the stored schedule until cancelled; called from the view's `.task`.
    public func run() async {
        async let holidayStatus: Void = holidays.run()
        async let permission: Void = followAccess()
        await refreshAuthorization()
        for await loaded in ScheduleRepository.observe(stores.settings) {
            show(loaded.settings, isUnreadable: loaded.isUnreadable)
        }
        await holidayStatus
        await permission
    }

    public func refreshAuthorization() async {
        authorization = await access.refresh()
    }

    /// Permission given or taken elsewhere: the Nudges card, or System Settings.
    private func followAccess() async {
        for await new in await access.updates() { authorization = new }
    }

    private func show(_ value: ScheduleSettings, isUnreadable: Bool) {
        settings = value
        isStoredUnreadable = isUnreadable
        syncFields()
    }

    /// The fields show the stored value, except the one being typed in.
    private func syncFields() {
        if editingField != .overtimeSeed { overtimeSeedText = OvertimeSeedText.text(settings.overtimeSeed) }
        if editingField != .defaultTitle { defaultTitleText = settings.defaultTitle }
    }

    // MARK: Writing

    /// An instant change (D1): written at once; a failure shows an alert and the control returns to the stored value.
    public func apply(_ change: @escaping @Sendable (inout ScheduleSettings) -> Void) async {
        do {
            try await write(change)
        } catch {
            failure = ScheduleStrings.changeFailed(ErrorStrings.reason(error))
        }
    }

    /// Writes the latest stored value with `change`, after any write still running, and shows it at once. Then asks
    /// for notifications the first time a change leaves automation on (D14). Throws when the write fails, after
    /// showing the stored value again.
    func write(_ change: @escaping @Sendable (inout ScheduleSettings) -> Void) async throws {
        let previous = lastWrite
        let current = Task { @MainActor in
            await previous?.value
            return try await self.store(change)
        }
        lastWrite = Task { _ = await current.result }
        let written = try await current.value
        if written.automation.isEnabled, authorization == .notDetermined {
            authorization = await access.request()
        }
    }

    private func store(_ change: (inout ScheduleSettings) -> Void) async throws -> ScheduleSettings {
        let latest = await ScheduleRepository.load(from: stores.settings)
        var next = latest.settings
        change(&next)
        guard next != latest.settings || latest.isUnreadable else { return next }
        show(next, isUnreadable: false)
        do {
            try await ScheduleRepository.save(next, to: stores.settings)
        } catch {
            LogCategory.schedule.logger.error("Saving failed: \(String(describing: error), privacy: .private)")
            show(latest.settings, isUnreadable: latest.isUnreadable)
            throw error
        }
        return next
    }

    // MARK: Actions

    /// Return in a field, or the field losing focus: stores what it holds. Text that isn't a time is kept while the
    /// field has focus, so it can be corrected, and gives way to the stored value once it hasn't (D25).
    public func commit(_ field: Field) async {
        switch field {
        case .overtimeSeed:
            guard let seed = OvertimeSeedText.duration(overtimeSeedText, locale: locale) else {
                if editingField != .overtimeSeed { overtimeSeedText = OvertimeSeedText.text(settings.overtimeSeed) }
                return
            }
            await apply { $0.overtimeSeed = seed }
        case .defaultTitle:
            let title = defaultTitleText
            await apply { $0.defaultTitle = title }
        }
        if editingField != field { syncFields() }
    }

    /// After the user confirmed: the defaults in one write, keeping the existing overtime (D1).
    public func resetDefaults() async {
        await apply { settings in
            let seed = settings.overtimeSeed
            settings = ScheduleDefaults.settings
            settings.overtimeSeed = seed
        }
        LogCategory.schedule.logger.notice("Settings reset to the defaults")
    }

    /// Stores the country, dropping the region, and downloads its holidays unless cached (D17 b); `nil` turns
    /// holidays off.
    public func chooseCountry(_ countryCode: String?) async {
        guard countryCode != settings.holidays.region?.countryCode else { return }
        await apply { $0.holidays.region = countryCode.map { HolidayRegion(countryCode: $0) } }
        guard let countryCode, countryCode == settings.holidays.region?.countryCode else { return }
        await holidays.downloadIfMissing(countryCode: countryCode)
    }

    public func chooseSubdivision(_ code: String?) async {
        await apply { $0.holidays.region?.subdivisionCode = code }
    }

    /// Opens the Workweek Schedule dialog on the stored value (D32).
    public func configureWorkweek() {
        workweekEditor = WorkweekEditor(screen: self)
    }

    /// Opens the Lunch Deduction dialog on the stored rule (D33).
    public func configureLunch() {
        lunchEditor = LunchEditor(screen: self)
    }

    var locale: Locale { calendar.locale ?? .autoupdatingCurrent }
}
