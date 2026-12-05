import Foundation

/// The rule for a tag's weekly target (spec tags D3).
public enum TagTarget {
    /// The smallest and largest weekly target.
    public static let range = Duration.minutes(halfHourMinutes)...Duration.hours(maximumHours)
    /// Targets are set in half-hour steps.
    public static let step = Duration.minutes(halfHourMinutes)

    private static let halfHourMinutes = 30
    private static let maximumHours = 100

    /// Whether `target` lies in `range` and on a `step`.
    public static func isValid(_ target: Duration) -> Bool {
        range.contains(target) && target.components.attoseconds == 0
            && target.components.seconds % step.components.seconds == 0
    }
}
