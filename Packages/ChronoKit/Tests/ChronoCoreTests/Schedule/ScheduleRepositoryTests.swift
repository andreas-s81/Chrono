import ChronoCore
import Foundation
import Synchronization
import Testing

/// The in-memory settings, except that the first observation fails.
private final class FlakySettingsStore: SettingsStore {
    struct Failure: Error {}

    let inner = InMemoryStores().settings
    private let observations = Mutex(0)

    var observationCount: Int { observations.withLock(\.self) }

    func value<T: Codable & Sendable>(_ type: T.Type, for key: SettingKey) async throws -> T? {
        try await inner.value(type, for: key)
    }

    func observeValue<T: Codable & Sendable>(_ type: T.Type, for key: SettingKey)
        -> AsyncThrowingStream<T?, any Error>
    {
        let count = observations.withLock { count in
            count += 1
            return count
        }
        guard count > 1 else { return AsyncThrowingStream { $0.finish(throwing: Failure()) } }
        return inner.observeValue(type, for: key)
    }

    func setValue<T: Codable & Sendable>(_ value: T?, for key: SettingKey) async throws {
        try await inner.setValue(value, for: key)
    }
}

@Suite("ScheduleRepository: following the schedule", .timeLimit(.minutes(1)))
struct ScheduleRepositoryTests {
    @Test("A failed observation reads as unreadable, then starts again after the retry delay and keeps following")
    func resubscribes() async throws {
        let store = FlakySettingsStore()
        try await ScheduleRepository.save(settings { $0.defaultTitle = "Focus" }, to: store)
        let delays = Mutex<[Duration]>([])
        var values = ScheduleRepository.observe(store) { delay in delays.withLock { $0.append(delay) } }
            .makeAsyncIterator()

        #expect(await values.next()?.isUnreadable == true)
        #expect(await values.next()?.settings.defaultTitle == "Focus")
        #expect(delays.withLock(\.self) == [Resubscription.retryDelay])
        #expect(store.observationCount == 2)

        try await ScheduleRepository.save(settings { $0.defaultTitle = "Admin" }, to: store)
        #expect(await values.next()?.settings.defaultTitle == "Admin")
    }
}
