/// A time of day in minutes since midnight (spec schedule D5).
public struct TimeOfDay: Sendable, Hashable, Comparable {
    public var minutes: Int

    public init(minutes: Int) {
        self.minutes = minutes
    }

    public init(hour: Int, minute: Int = 0) {
        self.init(minutes: hour * Self.minutesPerHour + minute)
    }

    public var hour: Int { minutes / Self.minutesPerHour }
    public var minute: Int { minutes % Self.minutesPerHour }

    private static let minutesPerHour = 60

    public static func < (lhs: TimeOfDay, rhs: TimeOfDay) -> Bool { lhs.minutes < rhs.minutes }
}

/// The core focus window (spec schedule D5). Shown and stored; nothing enforces it in V1.
public struct CoreWindow: Sendable, Equatable {
    public var start: TimeOfDay
    public var end: TimeOfDay

    public init(start: TimeOfDay, end: TimeOfDay) {
        self.start = start
        self.end = end
    }

    /// Both ends within one day, on the step, and in order.
    public var isValid: Bool {
        let step = ScheduleLimits.timeStepMinutes
        let day = ScheduleLimits.minutesPerDay
        return start.minutes >= 0 && end.minutes < day && start < end
            && start.minutes.isMultiple(of: step) && end.minutes.isMultiple(of: step)
    }
}
