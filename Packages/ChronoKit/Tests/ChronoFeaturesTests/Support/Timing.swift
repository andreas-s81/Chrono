import Foundation

/// How many times longer than on the development Mac a time budget may run: the hosted CI runner is a virtual
/// machine that is slower and noisier, so there (`CI` is set) the budgets are scaled. Same rule as in `ChronoDataTests`.
let budgetScale = ProcessInfo.processInfo.environment["CI"] == nil ? 1 : 3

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
