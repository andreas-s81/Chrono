import Foundation
import Testing

/// How long `eventually` waits before it records an issue. It is a guard against a hang, not a latency check: the
/// fakes answer at once, but `make test-unit` runs five bundles in parallel with coverage on, and a starved main actor
/// has taken over 3 s there. Latency budgets live in the performance suites.
let eventuallyPatience: Duration = .seconds(10)

/// Waits until `condition` holds, yielding to other tasks in between; records an issue after `limit`.
/// View models update from store observations on other tasks, so tests wait for the state instead of sleeping.
@MainActor
func eventually(
    within limit: Duration = eventuallyPatience,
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
