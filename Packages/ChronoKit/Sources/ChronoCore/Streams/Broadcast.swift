import Foundation
import Synchronization

/// Hands each value to every open stream: the sources, centers and services that let several callers follow one
/// thing. A stream is dropped as soon as its caller stops iterating.
public final class Broadcast<Element: Sendable>: Sendable {
    private let continuations = Mutex<[UUID: AsyncStream<Element>.Continuation]>([:])
    private let bufferingPolicy: AsyncStream<Element>.Continuation.BufferingPolicy

    public init(bufferingPolicy: AsyncStream<Element>.Continuation.BufferingPolicy = .unbounded) {
        self.bufferingPolicy = bufferingPolicy
    }

    /// How many streams are open.
    public var count: Int { continuations.withLock(\.count) }

    /// A new stream of every value from now on.
    public func stream() -> AsyncStream<Element> {
        open(first: nil)
    }

    /// A new stream that starts with `first`, then every value from now on.
    public func stream(startingWith first: Element) -> AsyncStream<Element> {
        open(first: first)
    }

    public func yield(_ value: Element) {
        for continuation in continuations.withLock({ Array($0.values) }) { continuation.yield(value) }
    }

    /// `first` is yielded under the lock, so no value sent meanwhile can arrive before it.
    private func open(first: Element?) -> AsyncStream<Element> {
        let id = UUID()
        let (stream, continuation) = AsyncStream<Element>.makeStream(bufferingPolicy: bufferingPolicy)
        continuations.withLock {
            $0[id] = continuation
            if let first { continuation.yield(first) }
        }
        continuation.onTermination = { [weak self] _ in
            _ = self?.continuations.withLock { $0.removeValue(forKey: id) }
        }
        return stream
    }
}
