import Foundation
import Testing

/// How many times a performance test repeats what it measures.
let timingRuns = 3

/// Whether this run is on the hosted CI runner (`CI` is set there).
private let isCI = ProcessInfo.processInfo.environment["CI"] != nil

/// How many times longer than on the development Mac an observation may take (persistence criterion 9, `nextValue`):
/// the hosted CI runner is a slower, shared virtual machine.
let budgetScale = isCI ? 3 : 1

extension Trait where Self == ConditionTrait {
    /// For the `*PerformanceTests` suites: their budgets are set on the development Mac and measured there, in
    /// `make check-task` and before every push. On the CI runner the wall clock also measures the other machines
    /// sharing it (foundation resolved decision 10).
    static var measuredOnAMac: Self {
        .enabled(if: !isCI, "wall-clock budgets are measured on a Mac (make test-perf), not on the shared CI runner")
    }
}

/// How long `operation` takes.
func measure(_ operation: () async throws -> Void) async rethrows -> Duration {
    let started = ContinuousClock.now
    try await operation()
    return ContinuousClock.now - started
}

/// The fastest of `runs` timings of `operation`. A budget is about the code; one sample also measures whatever else
/// the Mac is doing, and `make test-unit` runs five test bundles in parallel with coverage on.
func fastest(of runs: Int = timingRuns, _ operation: () async throws -> Void) async rethrows -> Duration {
    var best = try await measure(operation)
    for _ in 1..<max(runs, 1) {
        best = min(best, try await measure(operation))
    }
    return best
}
