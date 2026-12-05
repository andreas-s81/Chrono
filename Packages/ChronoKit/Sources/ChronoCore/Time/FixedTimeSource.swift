import Foundation

/// A `TimeSource` that always reports the same instant. For tests and previews.
public struct FixedTimeSource: TimeSource {
    public let now: Date

    public init(_ now: Date) {
        self.now = now
    }
}
