import AppKit
import ChronoCore
import Foundation
import Testing

@testable import ChronoSystem

@Suite("Session event source (spec automation D2)")
struct SessionEventSourceTests {
    private let now = Date(timeIntervalSince1970: 1_796_461_200)

    @Test("Unlock, wake and display wake each arrive with the time; the observers go with the stream")
    func returns() async {
        let workspace = NotificationCenter()
        let distributed = NotificationCenter()
        let source = WorkspaceSessionEventSource(
            time: FixedTimeSource(now), workspace: workspace, distributed: distributed)
        var events: AsyncStream<Date>.Iterator? = source.returns().makeAsyncIterator()
        #expect(source.observationCount == 1)

        distributed.post(name: WorkspaceSessionEventSource.screenUnlocked, object: nil)
        workspace.post(name: NSWorkspace.didWakeNotification, object: nil)
        workspace.post(name: NSWorkspace.screensDidWakeNotification, object: nil)
        workspace.post(name: NSWorkspace.willSleepNotification, object: nil)
        #expect(await events?.next() == now)
        #expect(await events?.next() == now)
        #expect(await events?.next() == now)

        events = nil
        #expect(source.observationCount == 0)
    }
}
