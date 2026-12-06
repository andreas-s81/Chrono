import Foundation
import Testing

@testable import ChronoCore

@Suite("Export encoders (spec data-portability D8–D10)")
struct ExportEncoderTests {
    private static let deep = ChronoCore.Tag(
        id: UUID(uuidString: "00000000-0000-0000-0000-0000000000A1") ?? UUID(), name: "deepwork",
        colorHex: "#ff6b35", sortOrder: 0)
    private static let ui = ChronoCore.Tag(
        id: UUID(uuidString: "00000000-0000-0000-0000-0000000000A2") ?? UUID(), name: "interface",
        colorHex: "#4ea8de", sortOrder: 1, isArchived: true, shortCode: "UI", summary: "Screens", kind: "Work",
        weeklyTarget: .hours(5))

    private static let entryID = UUID(uuidString: "00000000-0000-0000-0000-0000000000E1") ?? UUID()

    private static let lunch = Pause(
        id: UUID(), startedAt: dec(7, 10), endedAt: dec(7, 10, 15), kind: .idle)

    private func entry(
        _ title: String = "Plan, \"review\"", notes: String? = "line one\nline two", start: Date = dec(7, 9),
        end: Date = dec(7, 11), tags: [ChronoCore.Tag.ID] = [deep.id, ui.id], pauses: [Pause] = [lunch]
    ) -> TimeEntry {
        TimeEntry(
            id: Self.entryID, title: title, startedAt: start, endedAt: end,
            activeDuration: .seconds(
                end.timeIntervalSince(start) - pauses.reduce(0) { $0 + $1.endedAt.timeIntervalSince($1.startedAt) }),
            notes: notes, tagIDs: tags, pauses: pauses)
    }

    private func input(_ entries: [TimeEntry], range: DateInterval? = nil) -> ExportInput {
        ExportInput(
            entries: entries, tags: [Self.deep, Self.ui], range: range, exportedAt: dec(8, 12), calendar: berlin)
    }

    private func object(_ text: String) throws -> [String: Any] {
        try #require(JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
    }

    // MARK: JSON

    @Test("The JSON has the marker, the version and everything included")
    func jsonFull() throws {
        let text = ExportEncoder.json(input([entry()]), options: ExportOptions())
        let root = try object(text)
        #expect(root["format"] as? String == "chrono-export")
        #expect(root["format"] as? String != ReportEncoding.format)
        #expect(root["version"] as? Int == 1)
        #expect(root["exportedAt"] as? String == "2026-12-08T11:00:00Z")
        #expect(root["range"] == nil || root["range"] is NSNull)
        let tags = try #require(root["tags"] as? [[String: Any]])
        #expect(tags.count == 2)
        #expect(tags[1]["weeklyTargetSeconds"] as? Int == 18_000)
        #expect(tags[1]["shortCode"] as? String == "UI")
        #expect(tags[0]["shortCode"] == nil)
        let entries = try #require(root["entries"] as? [[String: Any]])
        let first = try #require(entries.first)
        #expect(first["id"] as? String == Self.entryID.uuidString)
        #expect(first["title"] as? String == "Plan, \"review\"")
        #expect(first["startedAt"] as? String == "2026-12-07T08:00:00Z")
        #expect(first["activeSeconds"] as? Int == 6_300)
        #expect((first["tags"] as? [String]) == [Self.deep.id.uuidString, Self.ui.id.uuidString])
        #expect(first["notes"] as? String == "line one\nline two")
        let pauses = try #require(first["pauses"] as? [[String: Any]])
        #expect(pauses.first?["kind"] as? String == "idle")
    }

    @Test("Each include off removes its fields and nothing else")
    func jsonIncludes() throws {
        let options = ExportOptions(includeTags: false, includeNotes: false, includePauses: false)
        let root = try object(ExportEncoder.json(input([entry()]), options: options))
        #expect(root["tags"] == nil)
        let first = try #require((root["entries"] as? [[String: Any]])?.first)
        #expect(Set(first.keys) == ["id", "title", "startedAt", "endedAt", "activeSeconds"])
    }

    // MARK: Days off (spec data-portability D7)

    private func inputWithDaysOff(_ entries: [TimeEntry] = []) -> ExportInput {
        ExportInput(
            entries: entries, tags: [Self.deep, Self.ui],
            daysOff: [DayOff(day: decDay(9), kind: .sick), DayOff(day: decDay(8), kind: .vacation)],
            range: nil, exportedAt: dec(8, 12), calendar: berlin)
    }

    @Test("The JSON lists the days off by day with the kind, and no key at all when the include is off")
    func jsonDaysOff() throws {
        let root = try object(ExportEncoder.json(inputWithDaysOff(), options: ExportOptions()))
        let marked = try #require(root["daysOff"] as? [[String: String]])
        #expect(marked == [["day": "2026-12-08", "kind": "vacation"], ["day": "2026-12-09", "kind": "sick"]])
        #expect(root["version"] as? Int == 1)

        let off = try object(ExportEncoder.json(inputWithDaysOff(), options: ExportOptions(includeDaysOff: false)))
        #expect(off["daysOff"] == nil)

        let none = try object(ExportEncoder.json(input([]), options: ExportOptions()))
        #expect((none["daysOff"] as? [Any])?.isEmpty == true)
    }

    @Test("Time off in lieu is written under its own key")
    func jsonKinds() throws {
        let marker = ExportInput(
            entries: [], tags: [], daysOff: [DayOff(day: decDay(8), kind: .timeOffInLieu)], range: nil,
            exportedAt: dec(8, 12), calendar: berlin)
        let root = try object(ExportEncoder.json(marker, options: ExportOptions()))
        #expect((root["daysOff"] as? [[String: String]])?.first?["kind"] == "timeOffInLieu")
    }

    @Test("Markdown names the kind in the day's heading; a marked day without entries still gets a section")
    func markdownDaysOff() {
        let worked = entry("Work", notes: nil, start: dec(8, 9), end: dec(8, 11), pauses: [])
        let text = ExportEncoder.markdown(inputWithDaysOff([worked]), options: ExportOptions())
        #expect(text.contains("## 2026-12-08 · Tue · 2h 00m · Vacation"))
        #expect(text.contains("## 2026-12-09 · Wed · Sick day\n"))
        #expect(!text.contains("No entries in this range."))

        let off = ExportEncoder.markdown(inputWithDaysOff([worked]), options: ExportOptions(includeDaysOff: false))
        #expect(!off.contains("Vacation") && !off.contains("2026-12-09"))
        #expect(off.contains("## 2026-12-08 · Tue · 2h 00m\n"))
    }

    @Test("The CSV is one row per entry and is the same with or without days off")
    func csvUnchanged() {
        let worked = entry("Work", notes: nil, start: dec(8, 9), end: dec(8, 11), pauses: [])
        let with = ExportEncoder.csv(inputWithDaysOff([worked]), options: ExportOptions(format: .csv))
        let without = ExportEncoder.csv(input([worked]), options: ExportOptions(format: .csv))
        #expect(with == without)
    }

    @Test("A range is written as its two ends, and an empty export has an empty list")
    func jsonRangeAndEmpty() throws {
        let range = DateInterval(start: dec(1, 0), end: dec(8, 0))
        let root = try object(ExportEncoder.json(input([], range: range), options: ExportOptions()))
        let written = try #require(root["range"] as? [String: String])
        #expect(written["from"] == "2026-11-30T23:00:00Z")
        #expect(written["to"] == "2026-12-07T23:00:00Z")
        #expect((root["entries"] as? [Any])?.isEmpty == true)
    }

    @Test("Entries come out oldest first and an entry without notes omits the key")
    func jsonOrderAndNilNotes() throws {
        let later = entry("B", notes: nil, start: dec(8, 9), end: dec(8, 10), pauses: [])
        let earlier = entry("A", start: dec(7, 9), end: dec(7, 10), pauses: [])
        let root = try object(ExportEncoder.json(input([later, earlier]), options: ExportOptions()))
        let entries = try #require(root["entries"] as? [[String: Any]])
        #expect(entries.map { $0["title"] as? String } == ["A", "B"])
        #expect(entries[1]["notes"] == nil)
        #expect((entries[1]["pauses"] as? [Any])?.isEmpty == true)
    }

    // MARK: CSV

    @Test("CSV has a header, CRLF rows and quotes what needs quoting")
    func csv() {
        let text = ExportEncoder.csv(input([entry()]), options: ExportOptions())
        let rows = text.components(separatedBy: "\r\n")
        #expect(rows[0] == "id,title,date,started_at,ended_at,active_seconds,tags,notes,break_seconds")
        #expect(text.hasSuffix("\r\n"))
        #expect(rows.last == "")
        let expected =
            "\(Self.entryID.uuidString),\"Plan, \"\"review\"\"\",2026-12-07,2026-12-07T08:00:00Z,2026-12-07T10:00:00Z,6300,deepwork;interface,\"line one\nline two\",900"
        #expect(text == rows[0] + "\r\n" + expected + "\r\n")
    }

    @Test("CSV columns follow the includes")
    func csvIncludes() {
        let bare = ExportEncoder.csv(
            input([entry()]), options: ExportOptions(includeTags: false, includeNotes: false, includePauses: false))
        #expect(bare.components(separatedBy: "\r\n")[0] == "id,title,date,started_at,ended_at,active_seconds")
        let onlyNotes = ExportEncoder.csv(
            input([entry(notes: nil)]), options: ExportOptions(includeTags: false, includePauses: false))
        #expect(onlyNotes.components(separatedBy: "\r\n")[0].hasSuffix("active_seconds,notes"))
        #expect(onlyNotes.components(separatedBy: "\r\n")[1].hasSuffix(",6300,"))
    }

    @Test("The CSV date is the local day, and an empty export is only the header")
    func csvDateAndEmpty() {
        let late = entry("Late", notes: nil, start: dec(7, 23, 30), end: dec(8, 0, 30), pauses: [])
        let row = ExportEncoder.csv(input([late]), options: ExportOptions()).components(separatedBy: "\r\n")[1]
        #expect(row.contains(",2026-12-07,"))
        #expect(ExportEncoder.csv(input([]), options: ExportOptions()).components(separatedBy: "\r\n").count == 2)
    }

    @Test("Unicode and an unknown tag id are written plainly")
    func csvUnicode() {
        let odd = entry("Büro ☕ 日本", notes: nil, tags: [UUID()], pauses: [])
        let text = ExportEncoder.csv(input([odd]), options: ExportOptions())
        #expect(text.contains(",Büro ☕ 日本,"))
        #expect(text.components(separatedBy: "\r\n")[1].hasSuffix(",5400,,,0") == false)
    }

    // MARK: Markdown

    @Test("Markdown has a section per day, oldest first, with entries, tags, notes and pauses")
    func markdown() {
        let monday = entry()
        let tuesday = entry(
            "Standup", notes: nil, start: dec(8, 9), end: dec(8, 9, 15), tags: [Self.deep.id], pauses: [])
        let text = ExportEncoder.markdown(input([tuesday, monday]), options: ExportOptions())
        let expected = """
            # Chrono time entries

            ## 2026-12-07 · Mon · 1h 45m

            - 09:00–11:00 Plan, "review" (1h 45m) #deepwork #interface — line one
              line two
              - paused 10:00–10:15 (idle)

            ## 2026-12-08 · Tue · 0h 15m

            - 09:00–09:15 Standup (0h 15m) #deepwork

            """
        #expect(text == expected)
    }

    @Test("Markdown without includes, an untitled entry, and an empty export")
    func markdownEdges() {
        let bare = ExportOptions(includeTags: false, includeNotes: false, includePauses: false)
        let untitled = entry("", start: dec(7, 9), end: dec(7, 10), pauses: [])
        let text = ExportEncoder.markdown(input([untitled]), options: bare)
        #expect(text.contains("- 09:00–10:00 Untitled (1h 00m)\n"))
        #expect(!text.contains("#" + "deepwork"))
        #expect(ExportEncoder.markdown(input([]), options: ExportOptions()).contains("No entries in this range."))
    }

    @Test("The text for each format comes from its encoder")
    func dispatch() {
        let data = input([entry()])
        for format in ExportFormat.allCases {
            var options = ExportOptions()
            options.format = format
            #expect(!ExportEncoder.text(data, options: options).isEmpty)
        }
        #expect(ExportFormat.allCases.map(\.fileExtension) == ["json", "csv", "md", "sqlite"])
        #expect(ExportOptions(format: .csv).fileName(today: decDay(7)) == "chrono-export-2026-12-07.csv")
    }

    // MARK: Ranges

    @Test("All time has no interval; the last 30 days include today")
    func recent() throws {
        #expect(ExportRange.allTime.interval(today: decDay(7), calendar: berlin) == nil)
        let interval = try #require(ExportRange.last30Days.interval(today: decDay(7), calendar: berlin))
        #expect(interval.start == berlin.date(from: DateComponents(year: 2026, month: 11, day: 8)))
        #expect(interval.end == dec(8, 0))
    }

    @Test("This quarter runs from its first day to the start of the next quarter, across the year end too")
    func quarter() throws {
        let q4 = try #require(ExportRange.thisQuarter.interval(today: decDay(7), calendar: berlin))
        #expect(q4.start == berlin.date(from: DateComponents(year: 2026, month: 10, day: 1)))
        #expect(q4.end == berlin.date(from: DateComponents(year: 2027, month: 1, day: 1)))
        let q1 = try #require(
            ExportRange.thisQuarter.interval(today: DayKey(year: 2027, month: 3, day: 31), calendar: berlin))
        #expect(q1.start == berlin.date(from: DateComponents(year: 2027, month: 1, day: 1)))
        #expect(q1.end == berlin.date(from: DateComponents(year: 2027, month: 4, day: 1)))
        let q2 = try #require(
            ExportRange.thisQuarter.interval(today: DayKey(year: 2027, month: 5, day: 5), calendar: berlin))
        #expect(q2.start == berlin.date(from: DateComponents(year: 2027, month: 4, day: 1)))
    }

    @Test("A custom range includes both end days, in either order, and an entry counts when it starts inside")
    func custom() throws {
        let range = ExportRange.custom(from: decDay(9), to: decDay(7))
        let interval = try #require(range.interval(today: decDay(20), calendar: berlin))
        #expect(interval.start == dec(7, 0))
        #expect(interval.end == dec(10, 0))
        let inside = entry(start: dec(9, 23, 59), end: dec(10, 1), pauses: [])
        let outside = entry(start: dec(10, 0), end: dec(10, 1), pauses: [])
        #expect(EntryRules.startsIn(inside, interval))
        #expect(!EntryRules.startsIn(outside, interval))
    }
}
