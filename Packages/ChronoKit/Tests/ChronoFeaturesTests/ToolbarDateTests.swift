import ChronoFeatures
import Foundation
import Testing

/// The toolbar's date label (spec "Toolbar"): today in the injected calendar's time zone, never the machine's.
@Suite("Toolbar date")
struct ToolbarDateTests {
    private static let english = Locale(identifier: "en_US_POSIX")

    private static func calendar(_ zone: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: zone))
        return calendar
    }

    @Test("Reads \"Today, Oct 24\" with the abbreviated month and the day")
    func format() throws {
        let calendar = try Self.calendar("UTC")
        let date = try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: 24, hour: 12)))

        #expect(TodayTitle.text(for: date, calendar: calendar, locale: Self.english) == "Today, Oct 24")
    }

    @Test("One minute after midnight it shows the next day")
    func midnight() throws {
        let calendar = try Self.calendar("Europe/Berlin")
        let before = try #require(
            calendar.date(from: DateComponents(year: 2026, month: 10, day: 24, hour: 23, minute: 59)))
        let after = try #require(calendar.date(byAdding: .minute, value: 2, to: before))

        #expect(TodayTitle.text(for: before, calendar: calendar, locale: Self.english) == "Today, Oct 24")
        #expect(TodayTitle.text(for: after, calendar: calendar, locale: Self.english) == "Today, Oct 25")
    }

    @Test("The same instant is a different day in another time zone")
    func timeZone() throws {
        let utc = try Self.calendar("UTC")
        let instant = try #require(utc.date(from: DateComponents(year: 2026, month: 10, day: 24, hour: 23, minute: 30)))

        #expect(TodayTitle.text(for: instant, calendar: utc, locale: Self.english) == "Today, Oct 24")
        #expect(
            TodayTitle.text(for: instant, calendar: try Self.calendar("Europe/Berlin"), locale: Self.english)
                == "Today, Oct 25")
    }

    @Test("The month and day follow the locale")
    func locale() throws {
        let calendar = try Self.calendar("UTC")
        let date = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 5, hour: 12)))

        let german = TodayTitle.text(for: date, calendar: calendar, locale: Locale(identifier: "de_DE"))

        #expect(german.hasPrefix("Today, "))
        #expect(german.contains("5"))
        #expect(german.contains("März") || german.contains("Mär"))
    }
}
