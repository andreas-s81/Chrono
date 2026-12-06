import AppKit
import SwiftUI
import Testing

@testable import ChronoFeatures

/// Real key events through `NSApplication` to a window that is never shown (spec timeline D16, criterion 11).
@Suite("TargetKeyboard", .serialized, .timeLimit(.minutes(1)))
@MainActor
struct TargetKeyboardTests {
    /// The keys a US layout has: ⌥⇧= types "+".
    private enum Key {
        static let minus = (characters: "-", code: UInt16(27))
        static let equals = (characters: "=", code: UInt16(24))
        static let plus = (characters: "+", code: UInt16(24))
    }

    @MainActor
    private struct Rig {
        let window: NSWindow
        let monitor: TargetKeyView
        let field: NSTextField
        let steps: StepLog

        init() {
            _ = NSApplication.shared
            field = NSTextField(frame: NSRect(x: 0, y: 0, width: 120, height: 22))
            steps = StepLog()
            window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 200, height: 100), styleMask: [.titled], backing: .buffered,
                defer: false)
            window.isReleasedWhenClosed = false
            let steps = steps
            monitor = TargetKeyView { steps.values.append($0) }
            window.contentView?.addSubview(field)
            window.contentView?.addSubview(monitor)
        }

        func press(_ key: (characters: String, code: UInt16), _ modifiers: NSEvent.ModifierFlags) throws {
            let event = try #require(
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0,
                    windowNumber: window.windowNumber, context: nil, characters: key.characters,
                    charactersIgnoringModifiers: key.characters, isARepeat: false, keyCode: key.code))
            NSApplication.shared.sendEvent(event)
        }
    }

    @Test("⌥−, ⌥+ (typed as ⌥⇧=) and ⌥= step the target; other modifiers and keys don't")
    func steps() throws {
        let rig = Rig()
        defer { rig.window.close() }

        try rig.press(Key.minus, .option)
        try rig.press(Key.plus, [.option, .shift])
        try rig.press(Key.equals, .option)
        #expect(rig.steps.values == [-1, 1, 1])

        try rig.press(Key.minus, [])
        try rig.press(Key.minus, [.option, .command])
        try rig.press(Key.minus, [.option, .control])
        try rig.press(Key.plus, .shift)
        #expect(rig.steps.values == [-1, 1, 1])
    }

    @Test("A text field keeps its characters")
    func typing() throws {
        let rig = Rig()
        defer { rig.window.close() }
        #expect(rig.window.makeFirstResponder(rig.field))

        try rig.press(Key.minus, .option)
        try rig.press(Key.plus, [.option, .shift])

        #expect(rig.steps.values.isEmpty)
        rig.window.makeFirstResponder(nil)
        try rig.press(Key.minus, .option)
        #expect(rig.steps.values == [-1])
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
        let event = try #require(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: .option, timestamp: 0,
                windowNumber: other.windowNumber, context: nil, characters: "-", charactersIgnoringModifiers: "-",
                isARepeat: false, keyCode: 27))
        NSApplication.shared.sendEvent(event)
        #expect(rig.steps.values.isEmpty)

        rig.monitor.removeFromSuperview()
        try rig.press(Key.minus, .option)
        #expect(rig.steps.values.isEmpty)
    }
}

/// Collects what a monitor reported.
@MainActor
final class StepLog {
    var values: [Int] = []
}
