import Foundation
import Testing

extension Trait where Self == ConditionTrait {
    /// For the `*PerformanceTests` suites: their budgets are set on the development Mac and measured there, in
    /// `make check-task` and before every push. On the CI runner the wall clock also measures the other machines
    /// sharing it (foundation resolved decision 10). Same trait as in `ChronoDataTests`.
    static var measuredOnAMac: Self {
        .enabled(
            if: ProcessInfo.processInfo.environment["CI"] == nil,
            "wall-clock budgets are measured on a Mac (make test-perf), not on the shared CI runner")
    }
}

/// The fastest of `runs` timings of `operation`. A budget is about the code; one sample also measures whatever else
/// the Mac is doing, and `make test-unit` runs five test bundles in parallel with coverage on.
@MainActor
func fastest(of runs: Int = 3, _ operation: @MainActor () async -> Void) async -> Duration {
    var best = Duration.seconds(Int64.max)
    for _ in 0..<max(runs, 1) {
        let started = ContinuousClock.now
        await operation()
        best = min(best, ContinuousClock.now - started)
    }
    return best
}
