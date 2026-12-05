import Foundation
import Testing

/// A `UserDefaults` suite of its own, so tests never read or write the real defaults. The suite is removed when
/// this object goes away.
final class ScratchDefaults {
    let name = "ChronoFeaturesTests.\(UUID().uuidString)"
    let defaults: UserDefaults

    init() throws {
        defaults = try #require(UserDefaults(suiteName: name))
    }

    deinit {
        defaults.removePersistentDomain(forName: name)
    }
}
