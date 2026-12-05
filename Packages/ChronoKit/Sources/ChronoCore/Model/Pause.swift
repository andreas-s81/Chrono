import Foundation

/// A stretch of wall-clock time inside a session or an entry that doesn't count as active time
/// (spec timer-core, D10).
public struct Pause: Identifiable, Sendable, Equatable, Codable {
    public var id: UUID
    public var startedAt: Date
    public var endedAt: Date
    public var kind: PauseKind

    public init(id: UUID = UUID(), startedAt: Date, endedAt: Date, kind: PauseKind = .manual) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.kind = kind
    }

    /// The pause's length, to the millisecond.
    public var duration: Duration { .between(startedAt, endedAt) }
}

/// Why paused time didn't count. Stored as its raw value; the schema's `CHECK` lists the same values, so a new
/// kind needs a migration.
public enum PauseKind: String, Sendable, Codable, CaseIterable {
    /// The user pressed Pause, or added the pause by hand.
    case manual
    /// Idle time removed after the idle prompt.
    case idle
}

extension [Pause] {
    /// The total length of the pauses.
    public var totalDuration: Duration {
        reduce(.zero) { $0 + $1.duration }
    }
}

extension ModelRules {
    /// Sorts `pauses` by start and checks that each one has a length, lies within `start…end` (`end == nil`
    /// means open-ended) and doesn't overlap the next. Touching pauses are allowed.
    static func validatedPauses(_ pauses: [Pause], from start: Date, to end: Date?)
        throws(EntryValidationError) -> [Pause]
    {
        let sorted = pauses.sorted { $0.startedAt < $1.startedAt }
        var previousEnd = start
        for pause in sorted {
            guard pause.endedAt > pause.startedAt else { throw .emptyPause }
            guard pause.startedAt >= start, end.map({ pause.endedAt <= $0 }) ?? true else {
                throw .pauseOutsideSpan
            }
            guard pause.startedAt >= previousEnd else { throw .pausesOverlap }
            previousEnd = pause.endedAt
        }
        return sorted
    }
}
