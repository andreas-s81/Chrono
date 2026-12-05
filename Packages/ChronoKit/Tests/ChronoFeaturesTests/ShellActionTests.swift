import ChronoCore
import ChronoFeatures
import SwiftUI
import Testing

/// The action registry behind the File, Timer and View › Command Palette items (spec "Action registry").
@Suite("Shell actions")
@MainActor
struct ShellActionTests {
    private let scratch: ScratchDefaults
    private let model: RootViewModel

    init() throws {
        scratch = try ScratchDefaults()
        model = RootViewModel(settings: InMemoryStores().settings, defaults: scratch.defaults)
    }

    /// Counts how often a handler ran.
    @MainActor
    final class Counter {
        var count = 0
    }

    @Test("With nothing registered, every action is disabled and does nothing", arguments: ShellAction.allCases)
    func unregisteredIsDisabled(action: ShellAction) {
        #expect(model.handler(for: action) == nil)
        #expect(!model.isEnabled(action))
        #expect(model.title(for: action) == action.title)

        model.perform(action)  // must not crash or do anything
    }

    @Test("A registered handler enables its action and runs once per perform")
    func registeredRunsOnce() {
        let counter = Counter()
        model.register(ShellActionHandler(isEnabled: true) { counter.count += 1 }, for: .newEntry)

        #expect(model.isEnabled(.newEntry))
        model.perform(.newEntry)

        #expect(counter.count == 1)
        #expect(!model.isEnabled(.commitTimer))
    }

    @Test("A handler's title replaces the default menu title")
    func titleOverride() {
        model.register(ShellActionHandler(title: "Pause", isEnabled: true) {}, for: .toggleTimer)

        #expect(model.title(for: .toggleTimer) == "Pause")
        #expect(model.title(for: .commitTimer) == "Stop & Commit")
    }

    @Test("Registering again replaces the handler")
    func reRegisterReplaces() {
        let first = Counter()
        let second = Counter()
        model.register(ShellActionHandler(isEnabled: true) { first.count += 1 }, for: .newEntry)
        model.register(ShellActionHandler(isEnabled: true) { second.count += 1 }, for: .newEntry)

        model.perform(.newEntry)

        #expect(first.count == 0)
        #expect(second.count == 1)
    }

    @Test("Unregistering disables the action again")
    func unregisterDisables() {
        let counter = Counter()
        model.register(ShellActionHandler(isEnabled: true) { counter.count += 1 }, for: .openCommandPalette)

        model.unregister(.openCommandPalette)
        model.perform(.openCommandPalette)

        #expect(!model.isEnabled(.openCommandPalette))
        #expect(counter.count == 0)
    }

    @Test("A handler that says it's disabled keeps the item disabled and doesn't run")
    func disabledHandlerDoesNotRun() {
        let counter = Counter()
        model.register(ShellActionHandler(isEnabled: false) { counter.count += 1 }, for: .commitTimer)

        model.perform(.commitTimer)

        #expect(!model.isEnabled(.commitTimer))
        #expect(counter.count == 0)
    }

    @Test("Default titles, shortcuts and hints match the spec's menu table")
    func defaults() {
        let expected: [(ShellAction, String, String?)] = [
            (.newEntry, "New Log Entry…", "⌘N"),
            (.newTag, "New Tag…", "⌘T"),
            (.toggleTimer, "Start Timer", nil),
            (.commitTimer, "Stop & Commit", "⌘⏎"),
            (.focusTagInput, "Add Tag…", "⌥T"),
            (.openCommandPalette, "Command Palette…", "⌘K"),
        ]
        #expect(ShellAction.allCases == expected.map(\.0))
        for (action, title, keycap) in expected {
            #expect(action.title == title, "\(action)")
            #expect(action.shortcut.map(ShortcutText.keycap) == keycap, "\(action)")
        }
        #expect(ShellAction.toggleTimer.accessibilityHint == "Space")
        #expect(ShellAction.openCommandPalette.keycap == "⌘K")
        #expect(ShellAction.allCases.count == 6)
    }
}
