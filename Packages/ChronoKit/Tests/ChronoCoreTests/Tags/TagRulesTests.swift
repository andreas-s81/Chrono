import ChronoCore
import Foundation
import Testing

/// Swift Testing also declares `Tag`; this file means Chrono's.
private typealias Tag = ChronoCore.Tag

private func calendar(firstWeekday: Int, zone: String = "Europe/Berlin") -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = Locale(identifier: "en_US_POSIX")
    calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
    calendar.firstWeekday = firstWeekday
    return calendar
}

private func date(_ text: String, in calendar: Calendar) throws -> Date {
    let style = Date.ISO8601FormatStyle(timeZone: calendar.timeZone).year().month().day()
        .time(includingFractionalSeconds: false).dateSeparator(.dash).timeSeparator(.colon)
    return try style.parse(text)
}

@Suite("TagWeek (spec tags D5)")
struct TagWeekTests {
    @Test("A Monday-first week runs Monday 00:00 to the next Monday 00:00")
    func mondayFirst() throws {
        let berlin = calendar(firstWeekday: 2)
        let week = try #require(
            TagWeek.interval(containing: try date("2026-12-05T10:00:00", in: berlin), calendar: berlin))
        #expect(week.start == (try date("2026-11-30T00:00:00", in: berlin)))
        #expect(week.end == (try date("2026-12-07T00:00:00", in: berlin)))
    }

    @Test("A Sunday-first week runs Sunday to Sunday")
    func sundayFirst() throws {
        let berlin = calendar(firstWeekday: 1)
        let week = try #require(
            TagWeek.interval(containing: try date("2026-12-05T10:00:00", in: berlin), calendar: berlin))
        #expect(week.start == (try date("2026-11-29T00:00:00", in: berlin)))
        #expect(week.end == (try date("2026-12-06T00:00:00", in: berlin)))
    }

    @Test("The week across a DST change is 167 hours long")
    func daylightSaving() throws {
        let berlin = calendar(firstWeekday: 2)
        let week = try #require(
            TagWeek.interval(containing: try date("2026-03-25T12:00:00", in: berlin), calendar: berlin))
        #expect(week.duration == 167 * 3_600)
    }
}

@Suite("TagProgress")
struct TagProgressTests {
    @Test(
        "Fraction is logged over target, not clamped",
        arguments: [(Duration.zero, 0.0), (.hours(2), 0.5), (.hours(4), 1.0), (.minutes(293), 1.220_833_333)])
    func fraction(logged: Duration, expected: Double) {
        let progress = TagProgress(logged: logged, target: .hours(4))
        #expect(abs(progress.fraction - expected) < 0.000_001)
    }

    @Test("Remaining time never goes below zero")
    func remaining() {
        #expect(TagProgress(logged: .minutes(210), target: .hours(4)).remaining == .minutes(30))
        #expect(TagProgress(logged: .hours(5), target: .hours(4)).remaining == .zero)
    }

    @Test("Percent text rounds to whole percent; past the target it is over")
    func percentAndOver() {
        let posix = Locale(identifier: "en_US_POSIX")
        let under = TagProgress(logged: .minutes(210), target: .hours(4))
        let over = TagProgress(logged: .minutes(270), target: .hours(4))
        #expect(under.percentText(locale: posix) == "88%")
        #expect(!under.isOver)
        #expect(over.percentText(locale: posix) == "113%")
        #expect(over.isOver)
    }

    @Test("Without a target there is no progress")
    func noTarget() {
        #expect(TagProgress.make(logged: .hours(3), target: nil) == nil)
        #expect(
            TagProgress.make(logged: .hours(3), target: .hours(4)) == TagProgress(logged: .hours(3), target: .hours(4)))
    }
}

@Suite("TagFilter (spec tags D13)")
struct TagFilterTests {
    private let tag = Tag(
        name: "Büro-admin", colorHex: "#ff6b35", sortOrder: 0, shortCode: "ADM", summary: "Inbox zero, invoices",
        kind: "Ops")

    @Test("An empty or blank query matches everything", arguments: ["", "  "])
    func emptyQuery(query: String) {
        #expect(TagFilter.matches(tag, query: query))
    }

    @Test(
        "Name, short code, type and description match, ignoring case and diacritics",
        arguments: ["buro", "BÜRO", "adm", "ops", "INVOICES", " inbox "])
    func matches(query: String) {
        #expect(TagFilter.matches(tag, query: query))
    }

    @Test("Other text doesn't match")
    func noMatch() {
        #expect(!TagFilter.matches(tag, query: "health"))
    }
}

@Suite("TagColorChoice (spec tags D11)")
struct TagColorChoiceTests {
    private let presets = ["#ff6b35", "#f9a03f", "#4ea8de"]

    private func tag(_ color: String, archived: Bool = false) -> Tag {
        Tag(name: "t\(color.dropFirst())", colorHex: color, sortOrder: 0, isArchived: archived)
    }

    @Test("The first preset when nothing is used")
    func nothingUsed() {
        #expect(TagColorChoice.defaultColor(from: presets, existing: []) == "#ff6b35")
    }

    @Test("The first preset no active tag uses, ignoring case and archived tags")
    func someUsed() {
        let existing = [tag("#FF6B35"), tag("#f9a03f", archived: true)]
        #expect(TagColorChoice.defaultColor(from: presets, existing: existing) == "#f9a03f")
    }

    @Test("The first preset again when all are used; nil without presets")
    func allUsed() {
        #expect(TagColorChoice.defaultColor(from: presets, existing: presets.map { tag($0) }) == "#ff6b35")
        #expect(TagColorChoice.defaultColor(from: [], existing: []) == nil)
    }
}
