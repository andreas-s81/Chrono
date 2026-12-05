import ChronoCore
import SwiftUI

extension EnvironmentValues {
    /// The app's stores. Defaults to empty in-memory fakes so previews work without a database.
    @Entry public var stores: Stores = InMemoryStores().stores
}
