import ChronoCore
import ChronoDesign
import SwiftUI

/// Live Tracker & Today (spec tracker): the hero, the tiles, today's log and the shortcut bar.
public struct TrackerScreen: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    @Bindable private var model: TrackerViewModel
    private let openExport: () -> Void

    /// `openExport` shows Backup & Export (D12); the composition root provides it.
    public init(model: TrackerViewModel, openExport: @escaping () -> Void) {
        self.model = model
        self.openExport = openExport
    }

    public var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xxl) {
                    HeroCard(model: model)
                    // The running session moves the figures; once a minute is as fine as they are shown.
                    TimelineView(.everyMinute) { _ in TrackerTiles(stats: model.stats) }
                    DayLogList(model: model, openExport: openExport)
                }
                .padding(Spacing.huge)
            }
            ShortcutBar()
        }
        .background(theme.colors.surfaceBase)
        .background(SpaceKeyMonitor { Task { await model.controls.toggle() } })
        .task { await model.run() }
        // The sheet goes with the screen; left open in the model it would block ⌘↩ and ⌥T with nothing to see.
        .onDisappear { model.editor = nil }
        .sheet(item: $model.editor) { editor in
            EntryEditorSheet(model: editor, calendar: model.calendar, delete: deletion(of: editor))
                .chronoTheme(theme)
        }
        .alert(
            TrackerViewStrings.deleteTitle,
            isPresented: Binding(
                get: { model.pendingDeletion != nil }, set: { if !$0 { model.pendingDeletion = nil } }),
            presenting: model.pendingDeletion
        ) { entry in
            Button(TrackerViewStrings.deleteEntry, role: .destructive) { Task { await model.delete(entry) } }
            Button(TrackerStrings.cancel, role: .cancel) {}
        } message: { entry in
            Text(
                TrackerViewStrings.deleteMessage(
                    entry.activeDuration.formatted(DurationFormat.compact.locale(locale))))
        }
        .alert(
            TrackerViewStrings.timeline,
            isPresented: Binding(get: { model.failure != nil }, set: { if !$0 { model.failure = nil } }),
            presenting: model.failure
        ) { _ in
        } message: { failure in
            Text(failure)
        }
    }

    private func deletion(of editor: EntryEditorViewModel) -> (() -> Void)? {
        guard case .entry(let entry) = editor.mode else { return nil }
        return { model.requestDelete(entry) }
    }
}

/// The shortcuts at the bottom of the screen (D17).
struct ShortcutBar: View {
    @Environment(\.chronoTheme) private var theme

    var body: some View {
        HStack(spacing: Spacing.xl) {
            ShortcutHint(keys: ShellStrings.spaceKey, label: TrackerViewStrings.toggleHint)
            hint(.commitTimer, TrackerViewStrings.logHint)
            hint(.newEntry, TrackerViewStrings.newEntryHint)
            hint(.focusTagInput, TrackerViewStrings.tags)
            Spacer()
        }
        .padding(.horizontal, Spacing.huge)
        .padding(.vertical, Spacing.lg)
        .background(theme.colors.surfaceContainer)
    }

    @ViewBuilder private func hint(_ action: ShellAction, _ label: String) -> some View {
        if let keys = action.keycap {
            ShortcutHint(keys: keys, label: label)
        }
    }
}
