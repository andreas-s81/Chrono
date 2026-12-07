import Foundation

/// Following a store for the app's lifetime. A failed observation is reported, then started again after a pause,
/// so one bad read doesn't freeze what lives until quit (spec foundation, Concurrency).
public enum Resubscription {
    public typealias Sleep = @Sendable (Duration) async throws -> Void

    /// How long a failed observation waits before it starts again.
    public static let retryDelay: Duration = .seconds(5)

    /// The real pause, for the app; tests pass one they control.
    public static let systemSleep: Sleep = { try await Task.sleep(for: $0) }

    /// Follows `first` (or `observe()`), then `observe()` again after each failure, until cancelled or until a
    /// stream ends without failing. `failed` hears each failure, `apply` each value; both run on the caller's actor.
    public static func follow<Value: Sendable>(
        _ observe: () -> AsyncThrowingStream<Value, any Error>, first: AsyncThrowingStream<Value, any Error>? = nil,
        sleep: Sleep = systemSleep, isolation: isolated (any Actor)? = #isolation, failed: (any Error) -> Void,
        apply: (Value) async -> Void
    ) async {
        var stream = first ?? observe()
        while !Task.isCancelled {
            do {
                for try await value in stream { await apply(value) }
                return
            } catch {
                failed(error)
            }
            do {
                try await sleep(retryDelay)
            } catch {
                return
            }
            stream = observe()
        }
    }
}
