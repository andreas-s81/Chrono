import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

/// What choosing did, in order.
@MainActor
final class PaletteLog {
    var events: [String] = []
}

@MainActor
struct PaletteHarness {
    let log = PaletteLog()
    let allowed = PaletteAllowed()
    let model: CommandPaletteViewModel

    init(failing: Bool = false) {
        let stores = failing ? InMemoryStores().withFailingTags : InMemoryStores().stores
        let log = log
        let allowed = allowed
        model = CommandPaletteViewModel(
            stores: stores, canPresent: { allowed.value },
            actions: .init(
                go: { log.events.append("go \($0.rawValue)") }, show: { log.events.append("tag \($0.name)") },
                open: { log.events.append("entry \($0.title)") }))
    }

    /// The harness with its own stores filled in.
    init(tags: [ChronoCore.Tag] = [], entries: [TimeEntry] = []) async throws {
        let memory = InMemoryStores()
        for tag in tags { try await memory.stores.tags.insert(tag) }
        for entry in entries { try await memory.stores.entries.insert(entry) }
        let log = log
        let allowed = allowed
        model = CommandPaletteViewModel(
            stores: memory.stores, canPresent: { allowed.value },
            actions: .init(
                go: { log.events.append("go \($0.rawValue)") }, show: { log.events.append("tag \($0.name)") },
                open: { log.events.append("entry \($0.title)") }))
        await model.load()
    }
}

@MainActor
final class PaletteAllowed {
    var value = true
}

private func entry(_ title: String, day: Int, notes: String? = nil, tags: [ChronoCore.Tag] = []) -> TimeEntry {
    TimeEntry(
        title: title, startedAt: december(day, 9), endedAt: december(day, 10), activeDuration: .hours(1), notes: notes,
        tagIDs: tags.map(\.id))
}

private func tag(
    _ name: String, order: Int, code: String? = nil, summary: String? = nil, kind: String? = nil,
    archived: Bool = false
) -> ChronoCore.Tag {
    ChronoCore.Tag(
        name: name, colorHex: "#ff6b35", sortOrder: order, isArchived: archived, shortCode: code, summary: summary,
        kind: kind)
}

@MainActor
@Suite("CommandPaletteViewModel")
struct CommandPaletteViewModelTests {
    private func ids(_ model: CommandPaletteViewModel, _ kind: PaletteSectionKind) -> [String] {
        model.sections.first { $0.kind == kind }?.items.map(\.id) ?? []
    }

    private func titles(_ model: CommandPaletteViewModel) -> [String] {
        (model.sections.first { $0.kind == .entries }?.items ?? []).compactMap {
            if case .entry(let entry) = $0 { entry.title } else { nil }
        }
    }

    @Test("Before anything loads there are only the screens, all of them, and the first is highlighted")
    func destinationsOnly() {
        let harness = PaletteHarness()
        #expect(harness.model.sections.map(\.kind) == [.destinations])
        #expect(harness.model.items.count == ShellRoute.allCases.count)
        #expect(harness.model.highlighted == harness.model.items.first?.id)
    }

    @Test("An empty query lists the screens, five tags and the five newest entries")
    func defaults() async throws {
        let tags = (0..<7).map { tag("Tag\($0)", order: $0) }
        let entries = (1...9).map { entry("Entry \($0)", day: $0) }
        let harness = try await PaletteHarness(tags: tags, entries: entries)
        #expect(harness.model.sections.map(\.kind) == [.destinations, .tags, .entries])
        #expect(ids(harness.model, .tags).count == 5)
        #expect(titles(harness.model) == ["Entry 9", "Entry 8", "Entry 7", "Entry 6", "Entry 5"])
    }

    @Test("A query narrows each section, entries newest first and at most eight")
    func limits() async throws {
        let entries = (1...12).map { entry("Review \($0)", day: $0) }
        let harness = try await PaletteHarness(entries: entries)
        harness.model.query = "review"
        #expect(titles(harness.model).count == 8)
        #expect(titles(harness.model).first == "Review 12")
        #expect(harness.model.sections.map(\.kind) == [.entries])
    }

    @Test("A screen is found by its title, ignoring case")
    func destinations() async throws {
        let harness = try await PaletteHarness()
        harness.model.query = "TIMEL"
        #expect(ids(harness.model, .destinations) == ["route.timeline"])
        harness.model.query = "timer"
        #expect(ids(harness.model, .destinations) == ["route.tracker"], "the sidebar's name")
        harness.model.query = "tracker"
        #expect(ids(harness.model, .destinations) == ["route.tracker"], "the full name")
        harness.model.query = "settings"
        #expect(ids(harness.model, .destinations) == ["route.schedule"])
        harness.model.query = "SETTINGS"
        #expect(ids(harness.model, .destinations) == ["route.schedule"], "in any case")
    }

    @Test("Tags are found by name, short code, description and type; archived ones come last")
    func tagFields() async throws {
        let tags = [
            tag("DeepWork", order: 0, code: "DW"),
            tag("Admin", order: 1, summary: "Email and paperwork", kind: "Ops"),
            tag("OldDeep", order: 2, archived: true),
        ]
        let harness = try await PaletteHarness(tags: tags)
        harness.model.query = "deep"
        #expect(ids(harness.model, .tags) == [PaletteItem.tag(tags[0]).id, PaletteItem.tag(tags[2]).id])
        harness.model.query = "dw"
        #expect(ids(harness.model, .tags) == [PaletteItem.tag(tags[0]).id])
        harness.model.query = "paperwork"
        #expect(ids(harness.model, .tags) == [PaletteItem.tag(tags[1]).id])
        harness.model.query = "ops"
        #expect(ids(harness.model, .tags) == [PaletteItem.tag(tags[1]).id])
    }

    @Test("Entries are found by title, notes and the names of their tags")
    func entryFields() async throws {
        let work = tag("DeepWork", order: 0)
        let entries = [
            entry("Write spec", day: 1, notes: "Café meeting"), entry("Plan", day: 2, tags: [work]),
            entry("Unrelated", day: 3),
        ]
        let harness = try await PaletteHarness(tags: [work], entries: entries)
        harness.model.query = "cafe"
        #expect(titles(harness.model) == ["Write spec"])
        harness.model.query = "deep"
        #expect(titles(harness.model) == ["Plan"])
        harness.model.query = "write spec"
        #expect(titles(harness.model) == ["Write spec"])
        #expect(harness.model.tags(of: entries[1]).map(\.name) == ["DeepWork"])
    }

    @Test("Nothing matches: no sections, nothing highlighted")
    func noMatch() async throws {
        let harness = try await PaletteHarness(entries: [entry("Plan", day: 1)])
        harness.model.query = "zzzz"
        #expect(harness.model.sections.isEmpty)
        #expect(harness.model.highlighted == nil)
        harness.model.move(by: 1)
        harness.model.chooseHighlighted()
        #expect(harness.model.highlighted == nil)
        #expect(harness.model.isPresented == false)
    }

    @Test("The highlight starts on the first result, moves, stops at the ends and resets with the results")
    func highlight() async throws {
        let harness = try await PaletteHarness(entries: [entry("Plan", day: 1)])
        let model = harness.model
        let all = model.items.map(\.id)
        #expect(model.highlighted == all.first)
        model.move(by: -1)
        #expect(model.highlighted == all.first)
        model.move(by: 2)
        #expect(model.highlighted == all[2])
        model.move(by: 100)
        #expect(model.highlighted == all.last)
        model.query = "plan"
        #expect(model.highlighted == model.items.first?.id)
    }

    @Test("Choosing closes first and acts after the sheet has finished closing")
    func chooseThenDismiss() async throws {
        let work = tag("DeepWork", order: 0)
        let plan = entry("Plan", day: 1)
        let harness = try await PaletteHarness(tags: [work], entries: [plan])
        let model = harness.model
        model.present()

        model.choose(.destination(.timeline))
        #expect(model.isPresented == false)
        #expect(harness.log.events.isEmpty, "nothing happens while the sheet is still closing")
        model.didDismiss()
        #expect(harness.log.events == ["go timeline"])
        model.didDismiss()
        #expect(harness.log.events.count == 1, "a choice runs once")

        model.present()
        model.choose(.tag(work))
        model.didDismiss()
        model.present()
        model.choose(.entry(plan))
        model.didDismiss()
        #expect(harness.log.events == ["go timeline", "tag DeepWork", "entry Plan"])
    }

    @Test("Return chooses the highlighted result")
    func chooseHighlighted() async throws {
        let harness = try await PaletteHarness()
        harness.model.present()
        harness.model.query = "analyt"
        harness.model.chooseHighlighted()
        harness.model.didDismiss()
        #expect(harness.log.events == ["go analytics"])
    }

    @Test("Closing without choosing does nothing, and a stale choice is dropped when it opens again")
    func cancelAndStale() async throws {
        let harness = try await PaletteHarness()
        let model = harness.model
        model.present()
        model.cancel()
        model.didDismiss()
        #expect(harness.log.events.isEmpty)

        model.present()
        model.choose(.destination(.tags))
        model.present()  // the sheet never reported closing
        model.didDismiss()
        #expect(harness.log.events.isEmpty, "a stale choice must not run late")
    }

    @Test("It doesn't open while something else holds the window, or while it is open")
    func canPresent() async throws {
        let harness = try await PaletteHarness()
        harness.allowed.value = false
        #expect(harness.model.present() == false)
        #expect(harness.model.isPresented == false)
        harness.allowed.value = true
        #expect(harness.model.present())
        #expect(harness.model.present() == false)
    }

    @Test("Opening clears the last query")
    func clearsQuery() async throws {
        let harness = try await PaletteHarness()
        harness.model.present()
        harness.model.query = "tags"
        harness.model.cancel()
        harness.model.present()
        #expect(harness.model.query.isEmpty)
    }

    @Test("A failed load keeps the screens and says why")
    func loadFailure() async {
        let harness = PaletteHarness(failing: true)
        await harness.model.load()
        #expect(harness.model.failure != nil)
        #expect(harness.model.sections.map(\.kind) == [.destinations])
    }
}
