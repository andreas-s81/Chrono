import ChronoCore
import Foundation
import Testing

@Suite("ScheduleSettings (spec schedule D2–D5, D9)")
struct ScheduleSettingsTests {
    private func failure(_ value: ScheduleSettings) -> ScheduleValidationError? {
        do {
            _ = try value.validated()
            return nil
        } catch {
            return error
        }
    }

    @Test("The defaults are valid")
    func defaults() {
        #expect(failure(ScheduleDefaults.settings) == nil)
    }

    @Test("At least one day, and a weekly target of 0.5–112 h in half hours")
    func daysAndWeek() {
        #expect(failure(settings { $0.activeDays = [] }) == .noActiveDays)
        for bad: Duration in [.zero, .minutes(45), .minutes(112 * 60 + 30)] {
            #expect(failure(settings { $0.weeklyTarget = bad }) == .weeklyTargetOutOfRange)
        }
        #expect(failure(settings { $0.weeklyTarget = .minutes(30) }) == nil)
        #expect(failure(settings { $0.weeklyTarget = .hours(80) }) == nil)
    }

    @Test("An even split above 16 h a day is refused")
    func evenSplitTooLong() {
        let value = settings {
            $0.activeDays = [.monday, .tuesday]
            $0.weeklyTarget = .hours(45)
        }
        #expect(failure(value) == .dailyTargetOutOfRange(.monday))
    }

    @Test("Flexible days must be exactly the active days, in range, and add up")
    func flexible() {
        let full: [Weekday: Duration] = [
            .monday: .hours(9), .tuesday: .hours(9), .wednesday: .hours(9), .thursday: .hours(9), .friday: .hours(4),
        ]
        #expect(failure(settings { $0.distribution = .flexible(full) }) == nil)
        var short = full
        short[.friday] = .hours(3)
        #expect(failure(settings { $0.distribution = .flexible(short) }) == .flexibleSumMismatch(difference: .hours(1)))
        var extra = full
        extra[.sunday] = .hours(1)
        #expect(failure(settings { $0.distribution = .flexible(extra) }) == .flexibleDayNotActive(.sunday))
        var missing = full
        missing[.monday] = nil
        #expect(failure(settings { $0.distribution = .flexible(missing) }) == .dailyTargetOutOfRange(.monday))
        var odd = full
        odd[.monday] = .minutes(545)
        #expect(failure(settings { $0.distribution = .flexible(odd) }) == .dailyTargetOutOfRange(.monday))
    }

    @Test("The core window is in order and on quarter hours")
    func coreWindow() {
        for (start, end) in [(540, 540), (600, 540), (541, 600), (-15, 600), (540, 1_440)] {
            let value = settings {
                $0.coreWindow = CoreWindow(start: TimeOfDay(minutes: start), end: TimeOfDay(minutes: end))
            }
            #expect(failure(value) == .invalidCoreWindow, "\(start)–\(end)")
        }
        #expect(TimeOfDay(hour: 17, minute: 30).hour == 17)
        #expect(TimeOfDay(hour: 17, minute: 30).minute == 30)
    }

    @Test("Lunch deduction 15–90 min in 5 min steps after 3–8 h in half hours")
    func lunch() {
        for (deduction, threshold) in [(10, 300), (95, 300), (47, 300), (45, 150), (45, 495), (45, 310)] {
            let value = settings {
                $0.automation.lunch = LunchRule(deduction: .minutes(deduction), threshold: .minutes(threshold))
            }
            #expect(failure(value) == .lunchOutOfRange, "\(deduction) after \(threshold)")
        }
    }

    @Test("The lunch break starts on a quarter hour and lies inside the core window while automation is on (D7)")
    func lunchStart() {
        // Default window 09:00–17:30, a 45 minute break.
        for start in [8 * 60 + 45, 12 * 60 + 5, 16 * 60 + 50, 17 * 60 + 30] {
            let value = settings {
                $0.automation.lunch = LunchRule(
                    deduction: .minutes(45), threshold: .hours(5), start: TimeOfDay(minutes: start))
            }
            #expect(failure(value) == .lunchStartOutOfRange, "\(start)")
        }
        let fits = settings {
            $0.automation.lunch = LunchRule(
                deduction: .minutes(45), threshold: .hours(5), start: TimeOfDay(hour: 16, minute: 45))
        }
        #expect(failure(fits) == nil, "ends exactly at the window's end")
        let late = settings {
            $0.coreWindow = CoreWindow(start: TimeOfDay(hour: 13), end: TimeOfDay(hour: 21))
        }
        #expect(failure(late) == .lunchStartOutOfRange, "the default 12:00 lies before a 13:00 window")
        let off = settings {
            $0.coreWindow = CoreWindow(start: TimeOfDay(hour: 13), end: TimeOfDay(hour: 21))
            $0.automation.isEnabled = false
        }
        #expect(failure(off) == nil, "with automation off the break is not used")
    }

    @Test("Settings stored before the lunch start existed read as 12:00; a changed start survives a round trip")
    func lunchStartStored() throws {
        let old = try SettingsCoding.encode(ScheduleDefaults.settings, for: .schedule)
        #expect(!old.contains("startMinutes\":720"), "the default is not stored")
        let read = try SettingsCoding.decode(ScheduleSettings.self, from: old, for: .schedule)
        #expect(read.automation.lunch.start == TimeOfDay(hour: 12))

        let moved = settings {
            $0.automation.lunch = LunchRule(
                deduction: .minutes(45), threshold: .hours(5), start: TimeOfDay(hour: 12, minute: 30))
        }
        let json = try SettingsCoding.encode(moved, for: .schedule)
        #expect(json.contains("\"startMinutes\":750"))
        #expect(try SettingsCoding.decode(ScheduleSettings.self, from: json, for: .schedule) == moved)
        #expect(moved.automation.lunch.minutes == 750..<795)
    }

    @Test("The lunch switch and mode are stored only when not the default; older settings read on and Ask first")
    func lunchSwitchAndMode() throws {
        let old = try SettingsCoding.encode(ScheduleDefaults.settings, for: .schedule)
        #expect(!old.contains("isEnabled\":false") && !old.contains("mode"))
        let read = try SettingsCoding.decode(ScheduleSettings.self, from: old, for: .schedule)
        #expect(read.automation.lunch.isEnabled)
        #expect(read.automation.lunch.mode == .ask)

        let changed = settings {
            $0.automation.lunch.isEnabled = false
            $0.automation.lunch.mode = .automatic
        }
        let json = try SettingsCoding.encode(changed, for: .schedule)
        #expect(json.contains("\"lunch\":{\"deductionMinutes\":45,\"isEnabled\":false,\"mode\":\"automatic\""))
        #expect(try SettingsCoding.decode(ScheduleSettings.self, from: json, for: .schedule) == changed)

        let broken = json.replacingOccurrences(of: "\"automatic\"", with: "\"sometimes\"")
        #expect(throws: PersistenceError.self) {
            try SettingsCoding.decode(ScheduleSettings.self, from: broken, for: .schedule)
        }
    }

    @Test("The lunch presets are valid values")
    func lunchPresets() {
        for threshold in ScheduleLimits.lunchThresholdPresets {
            #expect(
                ScheduleLimits.isValid(
                    threshold, in: ScheduleLimits.lunchThreshold, step: ScheduleLimits.lunchThresholdStep))
        }
        for deduction in ScheduleLimits.lunchDeductionPresets {
            #expect(
                ScheduleLimits.isValid(
                    deduction, in: ScheduleLimits.lunchDeduction, step: ScheduleLimits.lunchDeductionStep))
        }
        #expect(ScheduleLimits.lunchThresholdPresets.contains(ScheduleDefaults.settings.automation.lunch.threshold))
        #expect(ScheduleLimits.lunchDeductionPresets.contains(ScheduleDefaults.settings.automation.lunch.deduction))
    }

    @Test("A region has a two-letter country and a matching subdivision")
    func region() {
        for (country, subdivision) in [("de", nil), ("DEU", nil), ("DE", "AT-1"), ("DE", "DE-"), ("DE", "DE-ABCD")] {
            let value = settings {
                $0.holidays.region = HolidayRegion(countryCode: country, subdivisionCode: subdivision)
            }
            #expect(failure(value) == .invalidRegion, "\(country) \(subdivision ?? "-")")
        }
        #expect(
            failure(settings { $0.holidays.region = HolidayRegion(countryCode: "DE", subdivisionCode: "DE-BY") }) == nil
        )
    }

    @Test("The stored JSON is readable and stays as it is")
    func goldenJSON() throws {
        let json = try SettingsCoding.encode(ScheduleDefaults.settings, for: .schedule)
        #expect(
            json == """
                {"activeDays":["monday","tuesday","wednesday","thursday","friday"],\
                "automation":{"idleThresholdMinutes":5,"isEnabled":true,\
                "lunch":{"deductionMinutes":45,"thresholdMinutes":300},"rhythm":"standard"},\
                "coreWindow":{"endMinutes":1050,"startMinutes":540},"holidays":{"adjustsQuota":false},\
                "weeklyTargetSeconds":144000}
                """)
    }

    @Test("Settings stored before the default title existed still read, and a title survives a round trip (D24)")
    func defaultTitle() throws {
        let old = try SettingsCoding.encode(ScheduleDefaults.settings, for: .schedule)
        #expect(!old.contains("defaultTitle"))
        #expect(try SettingsCoding.decode(ScheduleSettings.self, from: old, for: .schedule).defaultTitle == "")

        let titled = settings { $0.defaultTitle = "Focus" }
        let json = try SettingsCoding.encode(titled, for: .schedule)
        #expect(json.contains("\"defaultTitle\":\"Focus\""))
        #expect(try SettingsCoding.decode(ScheduleSettings.self, from: json, for: .schedule) == titled)
        #expect(failure(settings { $0.defaultTitle = String(repeating: "x", count: 501) }) == .defaultTitleTooLong)
    }

    @Test("The overtime seed is stored only when set, reads back, and stays within 1,000 hours (D25)")
    func overtimeSeed() throws {
        let plain = try SettingsCoding.encode(ScheduleDefaults.settings, for: .schedule)
        #expect(!plain.contains("overtimeSeed"))
        #expect(try SettingsCoding.decode(ScheduleSettings.self, from: plain, for: .schedule).overtimeSeed == .zero)

        let owed = settings { $0.overtimeSeed = .minutes(-330) }
        let json = try SettingsCoding.encode(owed, for: .schedule)
        #expect(json.contains("\"overtimeSeedSeconds\":-19800"))
        #expect(try SettingsCoding.decode(ScheduleSettings.self, from: json, for: .schedule) == owed)
        #expect(failure(settings { $0.overtimeSeed = .hours(1_000) }) == nil)
        #expect(failure(settings { $0.overtimeSeed = .hours(-1_001) }) == .overtimeSeedOutOfRange)
        #expect(failure(settings { $0.overtimeSeed = .milliseconds(1_500) }) == .overtimeSeedOutOfRange)
    }

    @Test("Flexible days and a region survive a round trip")
    func roundTrip() throws {
        let value = settings {
            $0.activeDays = [.monday, .sunday]
            $0.weeklyTarget = .hours(10)
            $0.distribution = .flexible([.monday: .hours(6), .sunday: .hours(4)])
            $0.holidays = HolidaySettings(
                region: HolidayRegion(countryCode: "DE", subdivisionCode: "DE-BY"), adjustsQuota: true)
            $0.automation.idleThreshold = .thirty
            $0.automation.rhythm = .deepSprint
        }
        let json = try SettingsCoding.encode(value, for: .schedule)

        #expect(json.contains("\"flexibleDaySeconds\":{\"monday\":21600,\"sunday\":14400}"))
        #expect(try SettingsCoding.decode(ScheduleSettings.self, from: json, for: .schedule) == value)
    }

    @Test(
        "Unknown names are refused, not guessed",
        arguments: [
            ("monday", "funday"), ("standard", "marathon"),
            ("\"idleThresholdMinutes\":5", "\"idleThresholdMinutes\":7"),
        ])
    func unknownValues(original: String, broken: String) throws {
        let json = try SettingsCoding.encode(ScheduleDefaults.settings, for: .schedule)
            .replacingOccurrences(of: original, with: broken)

        #expect(throws: PersistenceError.self) {
            try SettingsCoding.decode(ScheduleSettings.self, from: json, for: .schedule)
        }
    }

    @Test("A day key reads and writes yyyy-MM-dd and refuses days that don't exist")
    func dayKeys() {
        #expect(DayKey("2026-12-05") == day(12, 5))
        #expect(day(1, 6).description == "2026-01-06")
        for bad in ["2026-13-01", "2026-02-30", "26-01-01", "2026/01/01", "2026-1-01", "yesterday", ""] {
            #expect(DayKey(bad) == nil, "\(bad)")
        }
        #expect(day(12, 31).adding(days: 1) == day(1, 1, year: 2027))
        #expect(day(12, 7).weekday == .monday)
        #expect(DayKey(monday(0), calendar: berlin) == day(12, 7))
        #expect(day(1, 1) < day(2, 1))
    }

    @Test("Weekdays run from the calendar's first weekday")
    func weekdayOrder() {
        #expect(Weekday.ordered(firstWeekday: 2).first == .monday)
        #expect(Weekday.ordered(firstWeekday: 2).last == .sunday)
        #expect(Weekday.ordered(firstWeekday: 1).first == .sunday)
        #expect(Weekday(of: monday(12), calendar: berlin) == .monday)
    }
}
