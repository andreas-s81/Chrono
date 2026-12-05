import ChronoCore
import SwiftUI

extension EnvironmentValues {
    /// The app's stores. Defaults to empty in-memory fakes so previews work without a database.
    @Entry public var stores: Stores = InMemoryStores().stores

    /// The clock views read "now" from (B3: nothing else reads it). `App/` injects the same `SystemTimeSource`
    /// the stores use; previews and tests can inject a `FixedTimeSource`.
    @Entry public var timeSource: any TimeSource = SystemTimeSource()
}
