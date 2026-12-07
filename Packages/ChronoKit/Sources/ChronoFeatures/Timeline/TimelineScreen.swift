import ChronoCore
import ChronoDesign
import SwiftUI

/// Weekly Timeline (spec timeline): the header, the grid or month with its legend, and the side column.
public struct TimelineScreen: View {
    private enum Layout {
        static let sideWidth: CGFloat = 300
        /// Below this the side column goes under the grid.
        static let wideWidth: CGFloat = 860
        static let stackedGridHeight: CGFloat = 520
        static let gridID = "timeline.stacked.grid"
    }

    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    @Bindable private var model: TimelineViewModel
    @State private var isWide = true

    public init(model: TimelineViewModel) {
        self.model = model
    }

    public var body: some View {
        VStack(spacing: Spacing.lg) {
            TimelineHeader(model: model)
                .modifier(DaysOffPresentation(model: model.daysOff))
            if isWide { sideBySide } else { stacked }
        }
        .padding(Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onGeometryChange(for: Bool.self) {
            $0.size.width >= Layout.wideWidth
        } action: {
            isWide = $0
        }
        .background(theme.colors.surfaceBase)
        .background(TargetKeyMonitor { steps in Task { await model.adjustTarget(on: model.selectedDay, by: steps) } })
        .task(id: model.range) { await model.follow() }
        // The sheets go with the screen; left open in the model they would block ⌘N and ⌘↩ with nothing to see.
        .onDisappear {
            model.editor = nil
            model.daysOff.isAdding = false
        }
        .sheet(item: $model.editor, onDismiss: model.editorDismissed) { editor in
            EntryEditorSheet(model: editor, calendar: model.calendar)
                .chronoTheme(theme)
        }
        .modifier(TimelineAlerts(model: model))
    }

    private var sideBySide: some View {
        HStack(alignment: .top, spacing: Spacing.xl) {
            main
            ScrollViewReader { proxy in
                ScrollView {
                    TimelineSideColumn(model: model)
                }
                .scrollIndicators(.hidden)
                // The inspector is the last card: a click on a block must not fill it out of sight.
                .onChange(of: model.selection) {
                    guard model.selection != nil else { return }
                    proxy.scrollTo(TimelineAccessibilityID.inspector, anchor: .bottom)
                }
            }
            .frame(width: Layout.sideWidth)
        }
    }

    /// The side column sits under the grid, so the page is scrolled down to the presets or the inspector when a block
    /// is chosen or the view changes. The grid is what that shows, so the page goes back up to it (D20).
    private var stacked: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: Spacing.xl) {
                    main.frame(height: Layout.stackedGridHeight).id(Layout.gridID)
                    TimelineSideColumn(model: model)
                }
            }
            .onChange(of: model.selection) {
                if model.selection != nil { proxy.scrollTo(Layout.gridID, anchor: .top) }
            }
            .onChange(of: model.scope) { proxy.scrollTo(Layout.gridID, anchor: .top) }
        }
    }

    private var main: some View {
        VStack(spacing: Spacing.md) {
            if model.scope == .month {
                TimelineMonthGrid(model: model)
            } else {
                TimelineCanvas(model: model)
            }
            TimelineLegend(model: model)
        }
    }

}

/// Asking before a delete, and saying what went wrong.
private struct TimelineAlerts: ViewModifier {
    @Environment(\.locale) private var locale
    @Bindable var model: TimelineViewModel

    func body(content: Content) -> some View {
        content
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
                TimelineStrings.markAnywayTitle,
                isPresented: Binding(
                    get: { model.pendingDayOff != nil }, set: { if !$0 { model.pendingDayOff = nil } }),
                presenting: model.pendingDayOff
            ) { _ in
                Button(TimelineStrings.markDay) { Task { await model.confirmDayOff() } }
                    .accessibilityIdentifier(TimelineAccessibilityID.dayOffConfirm)
                Button(TrackerStrings.cancel, role: .cancel) {}
            } message: { pending in
                Text(TimelineStrings.markAnywayMessage(TagsStrings.entries(pending.entryCount)))
            }
            .alert(
                ShellStrings.weeklyTimeline,
                isPresented: Binding(get: { model.failure != nil }, set: { if !$0 { model.failure = nil } }),
                presenting: model.failure
            ) { _ in
            } message: { failure in
                Text(failure)
            }
    }
}

/// The day-off sheet (D24) and the alert when marking fails. On the header, apart from the entry editor's sheet.
private struct DaysOffPresentation: ViewModifier {
    @Environment(\.chronoTheme) private var theme
    @Bindable var model: DaysOffViewModel

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $model.isAdding) {
                DaysOffSheet(model: model).chronoTheme(theme)
            }
            .alert(DayOffStrings.failedTitle, isPresented: hasFailed, presenting: model.failure) { _ in
            } message: { message in
                Text(message)
            }
    }

    private var hasFailed: Binding<Bool> {
        Binding(get: { model.failure != nil }, set: { if !$0 { model.failure = nil } })
    }
}
