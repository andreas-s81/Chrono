import Foundation

/// How many times a performance test repeats what it measures.
let timingRuns = 3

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
