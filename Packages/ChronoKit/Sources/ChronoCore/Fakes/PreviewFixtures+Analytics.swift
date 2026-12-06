import Foundation

extension PreviewFixtures {
    /// Sixteen weeks of tracked time before the sample day, for the analytics previews and rendering tests: weekdays
    /// with two or three entries of changing length, the odd weekend session, a few skipped days, and the sample
    /// day's own tags. Deterministic: the same dates give the same entries.
    public struct History: Sendable {
        public let tags: [Tag]
        public let entries: [TimeEntry]
        /// The sample day's "now".
        public let now: Date

        public init(calendar: Calendar = .autoupdatingCurrent) {
            let sample = SampleDay(calendar: calendar)
            tags = sample.tags
            now = sample.now
            let today = calendar.startOfDay(for: sample.now)
            var entries: [TimeEntry] = []
            for back in 1...(Self.weeks * Self.daysPerWeek) {
                guard let day = calendar.date(byAdding: .day, value: -back, to: today) else { continue }
                entries += Self.entries(on: day, back: back, tags: sample.tags, calendar: calendar)
            }
            self.entries = entries
        }

        private static let weeks = 16
        private static let daysPerWeek = 7
        /// Every this many days nothing is tracked.
        private static let gap = 11
        private static let sessionsPerDay = 3
        private static let firstHour = 9

        private static func entries(on day: Date, back: Int, tags: [Tag], calendar: Calendar) -> [TimeEntry] {
            let weekday = calendar.component(.weekday, from: day)
            let isWeekend = weekday == 1 || weekday == 7
            guard back % gap != 0, !isWeekend || back % 5 == 0 else { return [] }
            let count = isWeekend ? 1 : sessionsPerDay
            return (0..<count).compactMap { index in
                // Lengths of 45 to 135 minutes in steps of 15, from a repeating pattern.
                let minutes = 45 + ((back * 7 + index * 3) % 7) * 15
                let hour = firstHour + index * 3 + back % 2
                guard let start = calendar.date(bySettingHour: hour, minute: (back * 5) % 4 * 15, second: 0, of: day)
                else { return nil }
                let end = start.addingTimeInterval(TimeInterval(minutes * ClockUnits.secondsPerMinute))
                let tag = (back + index) % (tags.count + 1)
                return TimeEntry(
                    id: id(back, index), title: "Work", startedAt: start, endedAt: end,
                    activeDuration: .minutes(minutes), tagIDs: tag < tags.count ? [tags[tag].id] : [])
            }
        }

        private static func id(_ day: Int, _ index: Int) -> UUID {
            UUID(uuid: (0xC5, 0x20, 0, 0, 0, 0, 0x40, 0, 0x80, 0, 0, 0, 0, UInt8(day), 0, UInt8(index)))
        }

        /// Writes the tags, the history and the sample day's running session into `stores` (expects them empty).
        public func load(into stores: Stores, session: ActiveSession?) async throws {
            for tag in tags { try await stores.tags.insert(tag) }
            for entry in entries { try await stores.entries.insert(entry) }
            if let session { try await stores.activeSession.save(session) }
        }
    }
}
