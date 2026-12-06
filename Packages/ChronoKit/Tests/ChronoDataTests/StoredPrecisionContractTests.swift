import ChronoCore
import Foundation
import Testing

/// Spec timer-core D6 (revision 3): stores keep times to the millisecond. The clock hands out times at the millisecond
/// their millisecond, and timer commands return the session as the store reads it back.
@Suite("Stored precision contract", .timeLimit(.minutes(1)))
struct StoredPrecisionContractTests {
    /// Sub-millisecond offsets spread over a day, as `Date.now` hands them out.
    private static let offsets: [TimeInterval] = (0..<500).map { index in
        Double(index) * 172.987_654_321 + Double(index % 7) * 0.000_123_4
    }

    private static let everything = DateInterval(start: .distantPast, end: .distantFuture)

    @Test("A time handed out by the clock reads back as the same millisecond", arguments: StoreKind.allCases)
    func sessionRoundTrip(_ kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        for offset in Self.offsets {
            let start = Date.testReference.addingTimeInterval(offset).atStoredMillisecond
            let session = ActiveSession(title: "Precise", firstStartedAt: start)
            try await stores.activeSession.save(session)
            let loaded = try #require(try await stores.activeSession.load())
            #expect(Duration.between(start, loaded.firstStartedAt) == .zero, "offset \(offset)")
        }
    }

    @Test("A command returns the session exactly as an observation then delivers it", arguments: StoreKind.allCases)
    func commandsReturnStoredValue(_ kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let time = ManualTimeSource(Date.testReference.addingTimeInterval(0.123_456_7).atStoredMillisecond)
        let service = TimerService(activeSession: stores.activeSession, time: time)
        var observed = stores.activeSession.observe().makeAsyncIterator()
        _ = try await observed.next()
        let started = try await service.start(SessionDraft(title: "Typed"))
        #expect(try await observed.next() == started)
        time.now = time.now.addingTimeInterval(61.987_654).atStoredMillisecond
        let paused = try await service.pause()
        #expect(try await observed.next() == paused)
        #expect(
            try await service.updateDraft(SessionDraft(title: "Renamed"), expecting: started.firstStartedAt).title
                == "Renamed")
    }

    @Test("A committed entry whose span ends just short of a second can still be edited", arguments: StoreKind.allCases)
    func committedEntryStaysValid(_ kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        for offset in Self.offsets.prefix(100) {
            let time = ManualTimeSource(Date.testReference.addingTimeInterval(offset).atStoredMillisecond)
            let service = TimerService(activeSession: stores.activeSession, time: time)
            _ = try await service.start(SessionDraft(title: "Edge"))
            time.now = time.now.addingTimeInterval(60.999_6).atStoredMillisecond
            let entry = try await service.commit()
            let stored = try #require(
                try await stores.entries.entries(overlapping: Self.everything).first { $0.id == entry.id })
            var renamed = stored
            renamed.title = "Renamed"
            try await stores.entries.update(renamed)
        }
    }

    @Test("A time at its stored millisecond stays in that millisecond and is stable")
    func middle() {
        for offset in Self.offsets {
            let date = Date.testReference.addingTimeInterval(offset)
            let stored = date.atStoredMillisecond
            #expect(abs(stored.timeIntervalSince(date)) < 0.001)
            #expect(stored.atStoredMillisecond == stored)
        }
    }
}
