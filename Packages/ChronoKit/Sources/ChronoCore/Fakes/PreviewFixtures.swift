import Foundation

/// Sample data reproducing the design's sample day (`spec/stitch_macos_personal_time_tracker/screen.png`),
/// so previews look like the mockups. Ids are fixed, so previews and tests are stable.
public enum PreviewFixtures {
    /// Thursday 2026-12-03, in `calendar`'s time zone: three finished entries and one running session.
    public struct SampleDay: Sendable {
        public let tags: [Tag]
        public let entries: [TimeEntry]
        public let session: ActiveSession
        /// The preview's "now": the running session then shows 01:42:24, as in the screenshot.
        public let now: Date

        public init(calendar: Calendar = .autoupdatingCurrent) {
            func at(_ hour: Int, _ minute: Int, _ second: Int = 0) -> Date {
                let components = DateComponents(
                    year: 2026, month: 12, day: 3, hour: hour, minute: minute, second: second)
                // Gregorian wall-clock times on a normal day always exist.
                return calendar.date(from: components) ?? Date(timeIntervalSince1970: 0)
            }

            let deepwork = Tag(id: fixedID(1), name: "deepwork", colorHex: "#ff6b35", sortOrder: 0)
            let interface = Tag(id: fixedID(2), name: "interface", colorHex: "#4ea8de", sortOrder: 1)
            let engineering = Tag(
                id: fixedID(3), name: "engineering", colorHex: "#f9a03f", isDefaultBillable: false, sortOrder: 2)
            tags = [deepwork, interface, engineering]

            entries = [
                TimeEntry(
                    id: fixedID(11), title: "Swift 6 Concurrency & CADisplayLink Audit",
                    startedAt: at(9, 15), endedAt: at(11, 0), activeDuration: .seconds(6_300),
                    isBillable: false, tagIDs: [engineering.id]),
                TimeEntry(
                    id: fixedID(12), title: "Design System Figma Token Sync & SVG Export",
                    startedAt: at(11, 30), endedAt: at(12, 45), activeDuration: .seconds(4_500),
                    isBillable: true, tagIDs: [interface.id]),
                TimeEntry(
                    id: fixedID(13), title: "Refactoring telemetry ingestion pipeline",
                    startedAt: at(14, 18, 22), endedAt: at(16, 0, 40), activeDuration: .seconds(6_138),
                    isBillable: true, notes: "Fixed memory leak in batch emitter", tagIDs: [deepwork.id]),
            ]

            session = ActiveSession(
                title: "Refactoring telemetry ingestion pipeline & unit test suite",
                firstStartedAt: at(16, 10), accumulated: .zero, resumedAt: at(16, 10), isBillable: true,
                tagIDs: [deepwork.id, engineering.id])
            now = at(17, 52, 24)
        }

        /// Writes the sample day into `stores` (expects them empty).
        public func load(into stores: Stores) async throws {
            for tag in tags { try await stores.tags.insert(tag) }
            for entry in entries { try await stores.entries.insert(entry) }
            try await stores.activeSession.save(session)
        }
    }

    /// In-memory stores already holding the sample day, for `#Preview`s.
    public static func populatedStores(calendar: Calendar = .autoupdatingCurrent) async -> InMemoryStores {
        let stores = InMemoryStores()
        // The fixtures pass validation (tested), so loading into empty fakes can't fail.
        try? await SampleDay(calendar: calendar).load(into: stores.stores)
        return stores
    }

    private static func fixedID(_ value: UInt8) -> UUID {
        UUID(uuid: (0xC4, 0x20, 0, 0, 0, 0, 0x40, 0, 0x80, 0, 0, 0, 0, 0, 0, value))
    }
}
