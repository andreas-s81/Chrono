import ChronoCore
import ChronoDesign
import Foundation
import Testing

@testable import ChronoFeatures

@Suite("TagEditorViewModel: the create / edit sheet (spec tags D1, D2, D10, D11, criterion 8)")
@MainActor
struct TagEditorViewModelTests {
    private let stores = InMemoryStores()
    private let posix = Locale(identifier: "en_US_POSIX")

    private func editor(_ mode: TagEditorViewModel.Mode = .create, existing: [Tag] = []) -> TagEditorViewModel {
        TagEditorViewModel(
            mode: mode, existing: existing, store: stores.tags, presets: TagPalette.presets, locale: posix)
    }

    @Test(
        "Name input: a space becomes -, a leading # is dropped, case is kept (D10)",
        arguments: [("deep work", "deep-work"), ("#learning", "learning"), ("##Ops Log", "Ops-Log")])
    func nameInput(typed: String, expected: String) {
        let model = editor()
        model.setName(typed)
        #expect(model.name == expected)
        #expect(model.nameError == nil)
        #expect(model.canSave)
    }

    @Test("A name with other characters shows the message and disables Save")
    func invalidName() {
        let model = editor()
        model.setName("a b!")
        #expect(model.name == "a-b!")
        #expect(model.nameError == "Use letters, digits, - and _ only.")
        #expect(!model.canSave)
    }

    @Test("An empty name disables Save without a message")
    func emptyName() {
        let model = editor()
        #expect(model.nameError == nil)
        #expect(!model.canSave)
    }

    @Test("The default colour is the first preset no active tag uses (D11)")
    func defaultColour() {
        let used = [tag("a", order: 0, color: TagPalette.presets[0]), tag("b", order: 1, color: TagPalette.presets[1])]
        #expect(editor(existing: used).colorHex == TagPalette.presets[2])
        #expect(editor().presets == TagPalette.presets)
    }

    @Test("The code placeholder is the name's first three letters, and is not saved (D1)")
    func codePlaceholder() async throws {
        let model = editor()
        model.setName("writing")
        #expect(model.codePlaceholder == "WRI")
        #expect(await model.save())
        #expect(try await stores.tags.tags(includeArchived: true).first?.shortCode == nil)
    }

    @Test("Kinds in use are offered as suggestions, once each, sorted (D2)")
    func kindSuggestions() {
        let existing = [
            tag("a", order: 0, kind: "Personal"), tag("b", order: 1, kind: "Ops"), tag("c", order: 2, kind: "Personal"),
        ]
        #expect(editor(existing: existing).kindSuggestions == ["Ops", "Personal"])
    }

    @Test("Field rules show their own messages")
    func fieldMessages() {
        let model = editor()
        model.setName("ok")
        model.setShortCode("1AB")
        model.kind = String(repeating: "k", count: 25)
        model.summary = String(repeating: "s", count: 201)
        model.targetText = "0.7"
        #expect(model.shortCodeError == "2–4 letters or digits, starting with a letter.")
        #expect(model.kindError == "At most 24 characters.")
        #expect(model.summaryError == "At most 200 characters.")
        #expect(model.targetError == "Between 0.5 and 100 hours, in half hours.")
        model.targetText = "lots"
        #expect(model.targetError == "Between 0.5 and 100 hours, in half hours.")
        #expect(!model.canSave)
    }

    @Test("The stepper moves in half hours within 0.5–100 h; from none, + starts at 0.5")
    func stepper() {
        let model = editor()
        model.stepTarget(up: true)
        #expect(model.targetText == "0.5")
        model.stepTarget(up: false)
        #expect(model.targetText == "0.5")
        model.targetText = "4.0"
        model.stepTarget(up: true)
        #expect(model.targetText == "4.5")
        model.targetText = "100"
        model.stepTarget(up: true)
        #expect(model.targetText == "100.0")
        model.targetText = "0.7"
        model.stepTarget(up: true)
        #expect(model.targetText == "1.0")
        model.targetText = "2.2"
        model.stepTarget(up: false)
        #expect(model.targetText == "1.5")
    }

    @Test("Create saves every field after the last sort position")
    func create() async throws {
        try await stores.tags.insert(tag("existing", order: 4))
        let model = editor(existing: try await stores.tags.tags(includeArchived: true))
        model.setName("writing")
        model.setShortCode("wrt")
        model.kind = "Personal"
        model.summary = "Essays"
        model.targetText = "4"

        #expect(await model.save())
        let saved = try #require(try await stores.tags.tags(includeArchived: true).first { $0.name == "writing" })
        #expect(saved.shortCode == "WRT")
        #expect(saved.kind == "Personal")
        #expect(saved.summary == "Essays")
        #expect(saved.weeklyTarget == .hours(4))
        #expect(saved.sortOrder == 5)
    }

    @Test("Edit keeps the id, sort order and archive state, and fills the fields")
    func edit() async throws {
        let original = tag("writing", order: 3, target: .minutes(270), code: "WRT", archived: true)
        try await stores.tags.insert(original)
        let model = editor(.edit(original), existing: [original])
        #expect(model.isEditing)
        #expect(model.targetText == "4.5")
        #expect(model.shortCode == "WRT")
        model.setName("essays")
        model.targetText = ""

        #expect(await model.save())
        let saved = try #require(try await stores.tags.tags(includeArchived: true).first)
        #expect(saved.id == original.id)
        #expect(saved.sortOrder == 3)
        #expect(saved.isArchived)
        #expect(saved.name == "essays")
        #expect(saved.weeklyTarget == nil)
    }

    @Test("A taken name or code is shown on its field; typing again clears it")
    func duplicates() async throws {
        let writing = tag("writing", order: 0, code: "WRT")
        try await stores.tags.insert(writing)
        let model = editor(existing: [writing])

        model.setName("Writing")
        #expect(await !model.save())
        #expect(model.nameError == "#Writing already exists")
        model.setName("essays")
        #expect(model.nameError == nil)

        model.setShortCode("wrt")
        #expect(await !model.save())
        #expect(model.shortCodeError == "WRT is already used by #writing")
        #expect(model.alertMessage == nil)
    }

    @Test("Any other failure keeps the sheet open with an alert")
    func unknownFailure() async {
        let model = TagEditorViewModel(
            mode: .create, existing: [], store: FailingTagStore(), presets: TagPalette.presets, locale: posix)
        model.setName("writing")
        #expect(await !model.save())
        #expect(model.alertMessage?.hasPrefix("Chrono couldn't save the tag.") == true)
    }
}
