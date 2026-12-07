import ChronoCore
import Foundation
import Testing

@Suite("ReportEncoding (spec analytics D12)")
struct ReportEncodingTests {
    private let tag = Tag(name: "deepwork", colorHex: "#ff6b35", sortOrder: 0)

    private func report(_ entries: [TimeEntry], range: AnalyticsRange = .sevenDays) -> AnalyticsReport {
        aggregates(entries, range: range, tagOrder: [tag.id]).report(
            session: nil, at: dec(9, 15), calendar: mondayFirst)
    }

    @Test("The CSV has a header and a row per day, with CRLF after every row")
    func csv() {
        let text = ReportEncoding.csv(report([workday(7, hours: 8), workday(8, hours: 1.5)]))
        let lines = text.components(separatedBy: "\r\n")

        #expect(lines.first == "date,tracked_seconds,target_seconds")
        #expect(lines.count == 7 + 2)
        #expect(lines.last == "")
        #expect(lines.contains("2026-12-07,28800,28800"))
        #expect(lines.contains("2026-12-08,5400,28800"))
        #expect(lines.contains("2026-12-06,0,0"))
        #expect(!text.replacingOccurrences(of: "\r\n", with: "").contains("\n"))
    }

    @Test("An empty range is still a header and its zero rows")
    func emptyCSV() {
        let lines = ReportEncoding.csv(report([])).components(separatedBy: "\r\n")
        #expect(lines.count == 7 + 2)
        #expect(lines[1] == "2026-12-03,0,28800")
    }

    @Test("The JSON names its format and version, the period, the figures and the categories")
    func json() throws {
        let entries = [workday(7, hours: 8, tags: [tag.id]), workday(8, hours: 4)]
        let text = ReportEncoding.json(report(entries), tagNames: [tag.id: "deepwork"], generatedAt: dec(9, 15))
        let object = try #require(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])

        #expect(object["format"] as? String == "chrono-report")
        #expect(object["version"] as? Int == 2)
        let period = try #require(object["period"] as? [String: Any])
        #expect(period["range"] as? String == "7D" && period["from"] as? String == "2026-12-03")
        #expect(period["to"] as? String == "2026-12-09" && period["days"] as? Int == 7)
        let summary = try #require(object["summary"] as? [String: Any])
        #expect(summary["trackedSeconds"] as? Int == 12 * 3_600)
        #expect(summary["goalSecondsPerDay"] as? Int == 8 * 3_600)
        #expect(summary["targetDays"] as? Int == 2)
        let peak = try #require(summary["peakWork"] as? [String: Any])
        #expect(peak["start"] as? String == "09:00" && peak["end"] as? String == "11:30")
        #expect((object["days"] as? [Any])?.count == 7)
        let categories = try #require(object["categories"] as? [[String: Any]])
        #expect(categories.map { $0["kind"] as? String } == ["tag", "noTag"])
        #expect(categories.first?["name"] as? String == "deepwork")
        #expect(categories.first?["percent"] as? Int == 67)
    }

    @Test("The JSON carries the overtime balance, its months and each counted day's overtime (spec analytics D25)")
    func overtimeJSON() throws {
        let entries = [workday(7, hours: 12), workday(8, hours: 4)]
        // Tuesday 8 December is time off in lieu: the report's own target is what analytics shows, the overtime
        // counts the kept 8 h.
        let tallies = [
            DayKey(year: 2026, month: 12, day: 7): OvertimeTally(logged: .hours(12), target: .hours(8)),
            DayKey(year: 2026, month: 12, day: 8): OvertimeTally(logged: .hours(4), target: .hours(8)),
        ]
        let months = (1...12).map { month in
            MonthOvertime(
                year: 2026, month: month,
                tally: month == 12 ? OvertimeTally(logged: .hours(16), target: .hours(16)) : nil)
        }
        let overtime = OvertimeReport(
            total: .hours(12), seed: .hours(12), breakdown: OvertimeBreakdown(months: months, earlier: nil),
            through: DayKey(year: 2026, month: 12, day: 8), tallies: tallies)
        let text = ReportEncoding.json(report(entries), overtime: overtime, tagNames: [:], generatedAt: dec(9, 15))
        let object = try #require(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])

        let block = try #require(object["overtime"] as? [String: Any])
        #expect(block["totalSeconds"] as? Int == 12 * 3_600 && block["seedSeconds"] as? Int == 12 * 3_600)
        #expect(block["through"] as? String == "2026-12-08")
        #expect(block["earlierSeconds"] == nil, "no counted day before the twelve months")
        let listed = try #require(block["months"] as? [[String: Any]])
        #expect(listed.map { $0["month"] as? String } == (1...12).map { String(format: "2026-%02d", $0) })
        #expect(listed[0]["overtimeSeconds"] == nil && listed[0]["loggedSeconds"] == nil)
        #expect(listed[11]["overtimeSeconds"] as? Int == 0 && listed[11]["targetSeconds"] as? Int == 16 * 3_600)

        let days = try #require(object["days"] as? [[String: Any]])
        let byDate = Dictionary(
            uniqueKeysWithValues: days.compactMap { day in (day["date"] as? String).map { ($0, day) } })
        #expect(byDate["2026-12-07"]?["overtimeSeconds"] as? Int == 4 * 3_600)
        #expect(byDate["2026-12-08"]?["overtimeSeconds"] as? Int == -4 * 3_600)
        #expect(byDate["2026-12-09"]?["overtimeSeconds"] == nil, "today isn't counted")
        #expect(byDate["2026-12-03"]?["overtimeSeconds"] == nil, "before the first entry")
    }

    @Test("An empty report writes nulls, not numbers, for what has no value")
    func emptyJSON() throws {
        let text = ReportEncoding.json(report([]), tagNames: [:], generatedAt: dec(9, 15))
        let object = try #require(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
        let summary = try #require(object["summary"] as? [String: Any])

        #expect(summary["trackedSeconds"] as? Int == 0)
        #expect(summary["peakWork"] == nil && summary["consistency"] == nil)
        #expect((object["categories"] as? [Any])?.isEmpty == true)
        #expect(text.contains("2026-12-09T14:00:00Z"))
    }

    @Test("Every range has its name in the JSON")
    func names() {
        let names = AnalyticsRange.allCases.map { range in
            ReportEncoding.json(
                aggregates([], range: range).report(session: nil, at: dec(9, 15), calendar: mondayFirst), tagNames: [:],
                generatedAt: dec(9, 15))
        }
        #expect(names[0].contains("\"7D\"") && names[1].contains("\"30D\""))
        #expect(names[2].contains("\"90D\"") && names[3].contains("\"YTD\""))
    }
}
