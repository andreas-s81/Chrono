import Foundation

extension PreviewFixtures {
    /// The tags screen's five sample tags (`chrono_tags_lightweight_projects/code.html`), each with this week's and
    /// all-time hours as in the design, relative to the sample day's "now".
    public struct TagCatalog: Sendable {
        public let tags: [Tag]
        public let entries: [TimeEntry]
        /// Thursday 2026-12-03 17:52, the sample day's "now".
        public let now: Date

        public init(calendar: Calendar = .autoupdatingCurrent) {
            let sample = SampleDay(calendar: calendar)
            now = sample.now
            // This week: entries ending an hour before "now". Earlier: the rest of the all-time total, 30 days back.
            // Gregorian date arithmetic on these dates always succeeds; the fallbacks are never used.
            let thisWeekEnd = calendar.date(byAdding: .hour, value: -1, to: now) ?? now
            let historyEnd = calendar.date(byAdding: .day, value: -Self.historyDays, to: thisWeekEnd) ?? now
            var tags: [Tag] = []
            var entries: [TimeEntry] = []
            for (index, row) in Self.rows.enumerated() {
                let tag = Tag(
                    id: Self.id(UInt8(index + 1)), name: row.0, colorHex: row.4, sortOrder: index,
                    shortCode: row.1, summary: row.2, kind: row.3, weeklyTarget: row.5)
                tags.append(tag)
                entries.append(Self.entry(Self.id(UInt8(index + 11)), tag, active: row.6, ending: thisWeekEnd))
                entries.append(Self.entry(Self.id(UInt8(index + 21)), tag, active: row.7 - row.6, ending: historyEnd))
            }
            self.tags = tags
            self.entries = entries
        }

        /// Name, code, summary, kind, colour, weekly target, this week, all time: the design's five rows.
        private static let rows: [(String, String, String, String, String, Duration, Duration, Duration)] = [
            (
                "deep-work", "DW", "High-entropy code, system design & architecture", "Personal", "#ff6b35",
                .hours(18), .minutes(860), .minutes(13_120)
            ),
            (
                "learning", "LRN", "CS whitepapers, Rust, compilers & math", "Personal", "#4ea8de",
                .hours(7), .minutes(375), .minutes(5_650)
            ),
            (
                "writing", "WRT", "Essays, technical digests & book chapters", "Personal", "#bb9af7",
                .hours(4), .minutes(210), .minutes(4_370)
            ),
            (
                "admin", "ADM", "Inbox zero, invoices, schedule sync, maintenance", "Ops", "#f9a03f",
                .hours(3), .minutes(130), .minutes(3_675)
            ),
            (
                "fitness", "FIT", "Strength training, mobility, zone 2 runs", "Health", "#2ec4b6",
                .hours(5), .minutes(285), .minutes(5_390)
            ),
        ]

        /// Writes the catalog into `stores` (expects them empty).
        public func load(into stores: Stores) async throws {
            for tag in tags { try await stores.tags.insert(tag) }
            for entry in entries { try await stores.entries.insert(entry) }
        }

        /// How many days back the history entries end: well before this week.
        private static let historyDays = 30

        private static func entry(_ id: UUID, _ tag: Tag, active: Duration, ending end: Date) -> TimeEntry {
            let start = end.addingTimeInterval(-Double(active.components.seconds))
            return TimeEntry(
                id: id, title: tag.summary ?? tag.name, startedAt: start, endedAt: end, activeDuration: active,
                tagIDs: [tag.id])
        }

        private static func id(_ value: UInt8) -> UUID {
            UUID(uuid: (0xC4, 0x20, 0, 0, 0, 0, 0x40, 0, 0x80, 0, 0, 0, 0, 0, 0x7A, value))
        }
    }

    /// In-memory stores holding the tag catalog, for the tags previews.
    public static func tagCatalogStores(calendar: Calendar = .autoupdatingCurrent) async -> InMemoryStores {
        let stores = InMemoryStores()
        // The catalog passes validation (tested), so loading into empty fakes can't fail.
        try? await TagCatalog(calendar: calendar).load(into: stores.stores)
        return stores
    }
}
