import AppKit
import SwiftUI
import Testing

@testable import ChronoFeatures

/// Real key events through `NSApplication` to a window that is never shown (spec tracker D7, criterion 2).
@Suite("TrackerKeyboard", .serialized, .timeLimit(.minutes(1)))
@MainActor
struct TrackerKeyboardTests {
    @MainActor
    private struct Rig {
        let window: NSWindow
        let monitor: SpaceKeyView
        let field: NSTextField
        let presses: Counter

        init() {
            _ = NSApplication.shared
            field = NSTextField(frame: NSRect(x: 0, y: 0, width: 120, height: 22))
            presses = Counter()
            window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 200, height: 100), styleMask: [.titled], backing: .buffered,
                defer: false)
            window.isReleasedWhenClosed = false
            let presses = presses
            monitor = SpaceKeyView(action: { presses.count += 1 })
            window.contentView?.addSubview(field)
            window.contentView?.addSubview(monitor)
        }

        /// A key press as the keyboard would produce it.
        func event(
            _ characters: String = " ", modifiers: NSEvent.ModifierFlags = [], isRepeat: Bool = false,
            in target: NSWindow? = nil
        ) throws -> NSEvent {
            try #require(
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0,
                    windowNumber: (target ?? window).windowNumber, context: nil, characters: characters,
                    charactersIgnoringModifiers: characters, isARepeat: isRepeat, keyCode: characters == " " ? 49 : 0))
        }

        /// Sends a key through the application, where local monitors see it first.
        func press(
            _ characters: String = " ", modifiers: NSEvent.ModifierFlags = [], isRepeat: Bool = false,
            in target: NSWindow? = nil
        ) throws {
            NSApplication.shared.sendEvent(
                try event(characters, modifiers: modifiers, isRepeat: isRepeat, in: target))
        }
    }

    @Test("Space acts when no text field has the focus; other keys and held keys don't")
    func space() throws {
        let rig = Rig()
        defer { rig.window.close() }

        try rig.press()
        #expect(rig.presses.count == 1)
        try rig.press("a")
        try rig.press(modifiers: .command)
        try rig.press(modifiers: .option)
        try rig.press(isRepeat: true)
        #expect(rig.presses.count == 1)
    }

    @Test("A text field keeps its spaces")
    func typing() throws {
        let rig = Rig()
        defer { rig.window.close() }
        #expect(rig.window.makeFirstResponder(rig.field))
        #expect(rig.window.firstResponder is NSText)

        try rig.press()
        let space = try rig.event()

        #expect(rig.presses.count == 0)
        // Handed back untouched, so the field editor types it.
        #expect(rig.monitor.handle(space) === space)
        rig.window.makeFirstResponder(nil)
        try rig.press()
        #expect(rig.presses.count == 1)
    }

    @Test("Keys for another window, and keys after the screen is gone, are left alone")
    func otherWindows() throws {
        let rig = Rig()
        let other = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 100, height: 100), styleMask: [.titled], backing: .buffered,
            defer: false)
        other.isReleasedWhenClosed = false
        defer {
            rig.window.close()
            other.close()
        }

        try rig.press(in: other)
        #expect(rig.presses.count == 0)
        rig.monitor.removeFromSuperview()
        try rig.press()
        #expect(rig.presses.count == 0)
    }

    @Test("A field that was focused when the screen appeared gives the focus up")
    func firstFocus() async {
        let rig = Rig()
        defer { rig.window.close() }
        rig.monitor.removeFromSuperview()
        rig.window.makeFirstResponder(rig.field)

        rig.window.contentView?.addSubview(rig.monitor)

        await eventually { !(rig.window.firstResponder is NSText) }
    }

    @Test("Asked to leave the focus alone, a focused field keeps it (the idle menu-bar panel)")
    func keptFocus() async throws {
        let rig = Rig()
        defer { rig.window.close() }
        // The rig's own monitor would release the field; take it out first.
        rig.monitor.removeFromSuperview()
        rig.window.makeFirstResponder(rig.field)

        rig.window.contentView?.addSubview(SpaceKeyView(releasesInitialFocus: false) {})
        try await Task.sleep(for: .milliseconds(100))

        #expect(rig.window.firstResponder is NSText)
    }
}
