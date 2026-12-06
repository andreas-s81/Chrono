import ChronoCore
import ChronoDesign
import Foundation
import Testing

@testable import ChronoFeatures

@Suite("TagsScreenViewModel: filter, archive, delete, reorder and Start", .timeLimit(.minutes(1)))
@MainActor
struct TagsScreenActionTests {
    private let stores = InMemoryStores()
    private let time = ManualTimeSource(saturday)
    private let scratch: ScratchDefaults

    private let writing = tag("writing", order: 0, target: .hours(4), code: "WRT", kind: "Ops")
    private let reading = tag("reading", order: 1)
    private let admin = tag("admin", order: 2)

    init() throws {
        scratch = try ScratchDefaults()
    }

    private func makeModel(_ using: Stores? = nil) -> TagsScreenViewModel {
        let using = using ?? stores.stores
        return TagsScreenViewModel(
            context: .init(
                stores: using, timer: TimerService(activeSession: using.activeSession, time: time),
                days: ManualDayChangeSource(), time: time, calendar: testCalendar),
            presets: TagPalette.presets, defaults: scratch.defaults)
    }

    private func started() async throws -> (TagsScreenViewModel, Task<Void, Never>) {
        for item in [writing, reading, admin] { try await stores.tags.insert(item) }
        let model = makeModel()
        let task = Task { await model.run() }
        await eventually { model.cards.count == 3 }
        return (model, task)
    }

    private func names(_ model: TagsScreenViewModel) -> [String] { model.cards.map(\.tag.name) }

    @Test("The filter matches name, code and type; no match is its own state (criterion 9)")
    func filter() async throws {
        let (model, task) = try await started()
        defer { task.cancel() }

        model.query = "ops"
        #expect(names(model) == ["writing"])
        #expect(model.activeCount == 3)
        model.query = "zzz"
        #expect(model.hasNoMatch)
        #expect(!model.isEmpty)
        model.clearFilter()
        #expect(names(model) == ["writing", "reading", "admin"])
        #expect(!model.hasNoMatch)
    }

    @Test("Archive hides the tag, keeps it on entries and the session; Unarchive restores its place (criterion 5)")
    func archive() async throws {
        let (model, task) = try await started()
        defer { task.cancel() }
        try await stores.entries.insert(entry(atHours(-2), minutes: 60, tags: [reading]))
        try await stores.activeSession.save(ActiveSession(title: "", firstStartedAt: atHours(-1), tagIDs: [reading.id]))

        await model.setArchived(true, id: reading.id)
        await eventually { names(model) == ["writing", "admin"] }
        #expect(model.activeCount == 2)
        #expect(
            try await stores.entries.entries(overlapping: .init(start: atHours(-3), end: saturday))
                .first?.tagIDs == [reading.id])
        #expect(try await stores.activeSession.load()?.tagIDs == [reading.id])

        model.showsArchived = true
        #expect(names(model) == ["writing", "reading", "admin"])
        await model.setArchived(false, id: reading.id)
        await eventually { model.activeCount == 3 }
        model.showsArchived = false
        #expect(names(model) == ["writing", "reading", "admin"])
    }

    @Test("Delete asks with the entry count, then removes the tag and keeps the entries (criterion 5)")
    func delete() async throws {
        let (model, task) = try await started()
        defer { task.cancel() }
        for hour in 1...37 {
            try await stores.entries.insert(entry(atHours(-Double(hour)), minutes: 5, tags: [writing]))
        }
        await eventually { model.cards.first?.entryCount == 37 }

        model.requestDelete(writing.id)
        let deletion = try #require(model.pendingDeletion)
        #expect(deletion.entryCount == 37)
        await model.confirmDelete(deletion)

        await eventually { names(model) == ["reading", "admin"] }
        #expect(model.pendingDeletion == nil)
        let entries = try await stores.entries.entries(overlapping: .init(start: atHours(-48), end: saturday))
        #expect(entries.count == 37)
        #expect(entries.allSatisfy { $0.tagIDs.isEmpty })
    }

    @Test("Move Up twice and dragging onto the first card give the same order (criterion 6)")
    func reorder() async throws {
        let (model, task) = try await started()
        defer { task.cancel() }
        #expect(!model.canMove(writing.id, by: -1))
        #expect(!model.canMove(admin.id, by: 1))

        await model.move(admin.id, by: -1)
        await eventually { names(model) == ["writing", "admin", "reading"] }
        await model.move(admin.id, by: -1)
        await eventually { names(model) == ["admin", "writing", "reading"] }

        await model.move(reading.id, onto: admin.id)
        await eventually { names(model) == ["reading", "admin", "writing"] }
    }

    @Test("Nothing reorders while a filter hides the neighbours")
    func noReorderWhileFiltering() async throws {
        let (model, task) = try await started()
        defer { task.cancel() }
        model.query = "i"

        #expect(!model.canMove(admin.id, by: -1))
        await model.move(admin.id, onto: writing.id)
        #expect(try await stores.tags.tags(includeArchived: false).map(\.name) == ["writing", "reading", "admin"])
    }

    @Test("Start begins a session on the tag, and switching commits the running one first (criterion 7)")
    func start() async throws {
        let (model, task) = try await started()
        defer { task.cancel() }

        await model.start(reading.id)
        await eventually { model.recordingTagID == reading.id }
        #expect(try await stores.activeSession.load()?.title == "Work")

        time.now = saturday.addingTimeInterval(45 * 60)
        await model.start(writing.id)
        await eventually { model.recordingTagID == writing.id }
        await eventually { model.cards.first { $0.id == reading.id }?.allTime == .minutes(45) }

        _ = try await TimerService(activeSession: stores.activeSession, time: time).pause()
        await eventually { model.recordingTagID == nil }
    }

    @Test("The view mode is remembered, grid by default (criterion 9, D12)")
    func viewMode() {
        let model = makeModel()
        #expect(model.viewMode == .grid)
        model.viewMode = .table
        #expect(makeModel().viewMode == .table)
    }

    @Test("Focus clears the filter so the card can be seen")
    func focus() async throws {
        let (model, task) = try await started()
        defer { task.cancel() }
        model.query = "zzz"

        model.focus(admin.id)
        #expect(model.focusedTagID == admin.id)
        #expect(model.cards.count == 3)
    }

    @Test("Focusing an archived tag shows archived cards so it can be seen (command-palette D6)")
    func focusArchived() async throws {
        let archived = tag("Old", order: 9, archived: true)
        try await stores.tags.insert(archived)
        let (model, task) = try await started()
        defer { task.cancel() }
        await eventually { model.cards.contains { $0.tag.id == admin.id } }
        #expect(!model.cards.contains { $0.tag.id == archived.id })

        model.focus(archived.id)
        #expect(model.showsArchived)
        #expect(model.cards.contains { $0.tag.id == archived.id })
        model.focus(admin.id)
        #expect(model.showsArchived, "focusing another tag leaves the choice alone")
    }

    @Test("A failed action is shown, not swallowed")
    func actionFailure() async throws {
        let model = makeModel(stores.withFailingTags)

        await model.start(writing.id)
        #expect(model.actionMessage != nil)
        model.actionMessage = nil
        await model.setArchived(true, id: writing.id)
        #expect(model.actionMessage != nil)
    }
}
