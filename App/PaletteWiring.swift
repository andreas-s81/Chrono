import AppKit
import ChronoCore
import ChronoFeatures
import SwiftUI

/// The command palette's connections to the other modules (spec command-palette "Wiring"). Composition only.
@MainActor
enum PaletteWiring {
    /// Builds the palette and makes the rest of the app respect it: while it is open, the tracker's editor
    /// commands do nothing (D1). Call it after the timeline has set its own `otherEditorIsOpen`.
    static func make(
        stores: Stores, shell: RootViewModel, tags: TagsDependencies, tracker: TrackerDependencies
    ) -> CommandPaletteViewModel {
        let palette = CommandPaletteViewModel(
            stores: stores, canPresent: { !windowHoldsASheet },
            actions: .init(
                go: { shell.select($0) },
                show: { tag in
                    shell.select(.tags)
                    // The screen may not have loaded yet, so it can't tell by itself that the tag is archived.
                    if tag.isArchived { tags.screen.showsArchived = true }
                    tags.screen.focus(tag.id)
                },
                open: { entry in
                    shell.select(.tracker)
                    tracker.screen.edit(.entry(entry))
                }))
        let otherEditorIsOpen = tracker.screen.otherEditorIsOpen
        tracker.screen.otherEditorIsOpen = { otherEditorIsOpen() || palette.isPresented }
        shell.register(ShellActionHandler(isEnabled: true) { palette.present() }, for: .openCommandPalette)
        return palette
    }

    /// The palette's sheet for the main window.
    static func sheet(for palette: CommandPaletteViewModel) -> ShellSheet {
        ShellSheet(
            isPresented: { palette.isPresented }, setPresented: { palette.isPresented = $0 },
            onDismiss: { palette.didDismiss() }, content: { AnyView(CommandPaletteSheet(model: palette)) })
    }

    /// Any sheet, alert, confirmation dialog or file panel on any window blocks the palette (D1). Not the key
    /// window: a sheet becomes the key window itself, and its own `attachedSheet` is `nil`.
    private static var windowHoldsASheet: Bool { NSApp.windows.contains { $0.attachedSheet != nil } }
}
