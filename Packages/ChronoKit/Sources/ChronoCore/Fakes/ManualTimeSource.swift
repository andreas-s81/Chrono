import Foundation
import Synchronization

/// A `TimeSource` whose time a test moves by hand, for behaviour that follows the clock (a week rolling over).
public final class ManualTimeSource: TimeSource {
    private let current: Mutex<Date>

    public init(_ now: Date) {
        current = Mutex(now)
    }

    /// The reported time; set it to move the clock.
    public var now: Date {
        get { current.withLock(\.self) }
        set { current.withLock { $0 = newValue } }
    }
}
