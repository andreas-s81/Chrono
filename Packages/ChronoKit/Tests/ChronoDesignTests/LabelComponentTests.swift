import ChronoDesign
import SwiftUI
import Testing

@MainActor
@Suite("Label and status components")
struct LabelComponentTests {
    // MARK: TagPill and ColorDot

    @Test("A tag pill shows the name with a leading #")
    func tagPillText() {
        #expect(TagPill(name: "deepwork", colorHex: "#ff6b35").displayText == "#deepwork")
    }

    @Test("A name that already starts with # isn't doubled")
    func tagPillKeepsSingleHash() {
        #expect(TagPill(name: "#deepwork", colorHex: "#ff6b35").displayText == "#deepwork")
    }

    @Test("A tag pill reads as \"Tag <name>\"")
    func tagPillAccessibility() {
        #expect(TagPill(name: "deepwork", colorHex: "#ff6b35").accessibilityText == "Tag deepwork")
        #expect(TagPill(name: "#deepwork", colorHex: "#ff6b35").accessibilityText == "Tag deepwork")
    }

    @Test("A valid tag colour is used as is, in both themes", arguments: ThemeID.allCases)
    func tagColorValid(theme: ThemeID) {
        let pill = TagPill(name: "deepwork", colorHex: "#4ea8de")

        #expect(pill.resolvedColor(in: .theme(for: theme)) == RGBA(red: 0x4e, green: 0xa8, blue: 0xde))
    }

    @Test(
        "An invalid or missing tag colour falls back to accentTertiary",
        arguments: [String?.none, "", "#gg0000", "4ea8de"]
    )
    func tagColorFallback(hex: String?) {
        for id in ThemeID.allCases {
            let theme = ChronoTheme.theme(for: id)
            #expect(
                TagPill(name: "x", colorHex: hex).resolvedColor(in: theme) == theme.colors.rgba.accentTertiary,
                "\(id)")
            #expect(ColorDot(colorHex: hex).resolvedColor(in: theme) == theme.colors.rgba.accentTertiary, "\(id)")
        }
    }

    @Test("A colour dot uses a valid colour and defaults to 8 pt")
    func colorDot() {
        let dot = ColorDot(colorHex: "#f9a03f")

        #expect(dot.resolvedColor(in: .obsidian) == RGBA(red: 0xf9, green: 0xa0, blue: 0x3f))
        #expect(dot.diameter == 8)
        #expect(ColorDot(colorHex: "#f9a03f", diameter: 12).diameter == 12)
    }

    @Test("Compact pills are smaller than regular ones")
    func tagPillSizes() {
        #expect(TagPill.Size.compact.horizontalPadding < TagPill.Size.regular.horizontalPadding)
        #expect(TagPill.Size.compact.radius == Radius.sm)
        #expect(TagPill.Size.regular.radius == Radius.md)
    }

    // MARK: StatusBadge

    @Test(
        "Badge text per state",
        arguments: [
            (StatusBadge.State.recording, "Recording active"),
            (.paused, "Timer paused"),
            (.idle, "Idle"),
        ])
    func badgeText(state: StatusBadge.State, expected: String) {
        #expect(state.title == expected)
        #expect(StatusBadge(state: state).accessibilityText == expected)
    }

    @Test("Badge colour token per state")
    func badgeColorToken() {
        #expect(StatusBadge.State.recording.colorToken == \ColorValues.accentPrimary)
        #expect(StatusBadge.State.paused.colorToken == \ColorValues.statusWarning)
        #expect(StatusBadge.State.idle.colorToken == \ColorValues.textMuted)
    }

    @Test("Only a recording badge pulses, and only without Reduce Motion")
    func badgePulse() {
        #expect(StatusBadge.State.recording.shouldPulse(reduceMotion: false))
        #expect(!StatusBadge.State.recording.shouldPulse(reduceMotion: true))
        #expect(!StatusBadge.State.paused.shouldPulse(reduceMotion: false))
        #expect(!StatusBadge.State.paused.shouldPulse(reduceMotion: true))
        #expect(!StatusBadge.State.idle.shouldPulse(reduceMotion: false))
        #expect(!StatusBadge.State.idle.shouldPulse(reduceMotion: true))
    }

    @Test("A badge that shouldn't pulse gets no animation")
    func badgeAnimation() {
        #expect(StatusBadge.State.recording.pulseAnimation(reduceMotion: true) == nil)
        #expect(StatusBadge.State.paused.pulseAnimation(reduceMotion: false) == nil)
        #expect(
            StatusBadge.State.recording.pulseAnimation(reduceMotion: false)
                == Motion.animation(Motion.pulseDot, reduceMotion: false))
    }

    // MARK: Keycap

    @Test(
        "Keycap accessibility labels spell out symbols",
        arguments: [
            ("⌘1", "Command 1"),
            ("⌥Space", "Option Space"),
            ("⇧⌘E", "Shift Command E"),
            ("⌃⌥⇧⌘K", "Control Option Shift Command K"),
            ("⌘⏎", "Command Return"),
            ("Space", "Space"),
            ("⌘,", "Command Comma"),
            ("⎋", "Escape"),
            ("⌫", "Delete"),
            ("⇥", "Tab"),
            ("⌘←", "Command Left Arrow"),
        ])
    func keycapLabels(keys: String, expected: String) {
        #expect(Keycap(keys).accessibilityText == expected)
    }

    @Test("A keycap shows its keys as written")
    func keycapDisplay() {
        #expect(Keycap("⌘1").keys == "⌘1")
    }
}
