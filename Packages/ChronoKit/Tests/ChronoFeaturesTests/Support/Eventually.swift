import Foundation
import Testing

/// Waits until `condition` holds, yielding to other tasks in between; records an issue after `limit`.
/// View models update from store observations on other tasks, so tests wait for the state instead of sleeping.
@MainActor
func eventually(
    within limit: Duration = .seconds(2),
    sourceLocation: SourceLocation = #_sourceLocation,
    _ condition: @MainActor () -> Bool
) async {
    let deadline = ContinuousClock.now + limit
    while !condition() {
        guard ContinuousClock.now < deadline else {
            Issue.record("condition not met within \(limit)", sourceLocation: sourceLocation)
            return
        }
        try? await Task.sleep(for: .milliseconds(5))  // best effort: a cancelled test just stops waiting
    }
}
