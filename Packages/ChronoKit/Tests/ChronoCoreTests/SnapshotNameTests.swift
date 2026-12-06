import Foundation
import Testing

@testable import ChronoCore

@Suite("Snapshot names (spec data-portability D2)")
struct SnapshotNameTests {
    private static let moment = Date(timeIntervalSince1970: 1_796_461_200)  // 2026-12-05 09:00:00 UTC

    @Test("A name carries the UTC date, the time and the kind")
    func make() {
        #expect(SnapshotName.make(kind: .daily, at: Self.moment) == "chrono-20261205-090000-daily.sqlite")
        #expect(
            SnapshotName.make(kind: .restore, at: Self.moment.addingTimeInterval(61))
                == "chrono-20261205-090101-restore.sqlite")
    }

    @Test("Every kind round-trips through its name", arguments: SnapshotKind.allCases)
    func roundTrip(kind: SnapshotKind) throws {
        let parsed = try #require(SnapshotName.parse(SnapshotName.make(kind: kind, at: Self.moment)))
        #expect(parsed.kind == kind)
        #expect(parsed.date == Self.moment)
    }

    @Test(
        "Anything that isn't exactly a snapshot name is refused",
        arguments: [
            "chrono.sqlite", "chrono-20261205-090000-daily.sqlite-wal", "chrono-20261205-090000-sometimes.sqlite",
            "chrono-20261205-0900-daily.sqlite", "chrono-2026120-0900000-daily.sqlite",
            "chrono-20261305-090000-daily.sqlite", "chrono-20261205-250000-daily.sqlite",
            ".chrono-20261205-090000-daily.sqlite.partial", "chrono-20261205-090000-daily.sqlite ",
            "chrono-٢٠٢٦١٢٠٥-090000-daily.sqlite", "", "-daily.sqlite",
        ])
    func refused(name: String) {
        #expect(SnapshotName.parse(name) == nil)
    }

    @Test("Only the scheduled kinds are automatic")
    func automatic() {
        #expect(SnapshotKind.allCases.filter(\.isAutomatic) == [.hourly, .daily, .weekly, .quit])
    }
}
