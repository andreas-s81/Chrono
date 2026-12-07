import ChronoCore
import Foundation

extension DayChangeSource {
    /// Runs `work` until cancelled, cancelling it and starting it over at every day change, so a model that follows
    /// "today" moves on at midnight. Returns when the day changes stop.
    @MainActor
    func restartingEachDay(_ work: @escaping @MainActor () async -> Void) async {
        var iterator = dayChanges().makeAsyncIterator()
        while !Task.isCancelled {
            let current = Task { await work() }
            let changed: Void? = await iterator.next()
            current.cancel()
            await current.value
            if changed == nil { return }
        }
    }
}
