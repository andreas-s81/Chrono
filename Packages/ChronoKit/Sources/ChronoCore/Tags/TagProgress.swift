import Foundation

/// A tag's progress this week. Not clamped: 22 h of an 18 h target shows as 122% and an overflow bar.
public struct TagProgress: Sendable, Equatable {
    public let logged: Duration
    public let target: Duration

    public init(logged: Duration, target: Duration) {
        self.logged = logged
        self.target = target
    }

    /// The progress for a tag's optional target; `nil` when it has none ("No target").
    public static func make(logged: Duration, target: Duration?) -> TagProgress? {
        target.map { TagProgress(logged: logged, target: $0) }
    }

    /// Logged time over the target; 0 for a zero target.
    public var fraction: Double { target > .zero ? logged / target : 0 }

    /// What is left to reach the target, never negative.
    public var remaining: Duration { max(.zero, target - logged) }

    /// Whether the target has been passed.
    public var isOver: Bool { logged > target }

    /// The fraction as a whole percentage: `88%`, `113%`. Halves round up, as people expect (112.5% → 113%),
    /// not to even.
    public func percentText(locale: Locale) -> String {
        fraction.formatted(
            .percent.rounded(rule: .toNearestOrAwayFromZero).precision(.fractionLength(0)).locale(locale))
    }
}
