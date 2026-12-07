import ChronoCore
import ChronoDesign
import SwiftUI

extension ScheduleScreen where Breaks == EmptyView, Appearance == EmptyView, Shortcuts == EmptyView {
    public init(model: ScheduleScreenViewModel, title: String) {
        self.init(
            model: model, title: title, breaks: { EmptyView() }, appearance: { EmptyView() },
            shortcuts: { EmptyView() })
    }
}

/// The screen's measures. Outside the view, because a generic type can't hold static values.
private enum ScheduleLayout {
    /// The column is as wide as a settings window, centred in a wider one.
    static let columnWidth: CGFloat = 760
}

/// The Settings screen (spec schedule "Screens"): header, the summary strip and four tabs, one column of cards each.
/// Other modules' cards come in through the slots: `breaks` after the automation card, `appearance` first on the
/// General tab and `shortcuts` after New Entries.
public struct ScheduleScreen<Breaks: View, Appearance: View, Shortcuts: View>: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.scenePhase) private var scenePhase
    @Bindable private var model: ScheduleScreenViewModel
    private let title: String
    private let breaks: Breaks
    private let appearance: Appearance
    private let shortcuts: Shortcuts

    /// `title` is the route's screen title, passed in by the composition root.
    public init(
        model: ScheduleScreenViewModel, title: String, @ViewBuilder breaks: () -> Breaks,
        @ViewBuilder appearance: () -> Appearance, @ViewBuilder shortcuts: () -> Shortcuts
    ) {
        self.model = model
        self.title = title
        self.breaks = breaks()
        self.appearance = appearance()
        self.shortcuts = shortcuts()
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                ScheduleHeader(title: title, model: model)
                SettingsSummaryStrip(model: model)
                SettingsTabBar(selection: $model.tab)
                VStack(spacing: Spacing.xl) { cards }
            }
            .frame(maxWidth: ScheduleLayout.columnWidth)
            .padding(Spacing.huge)
            .frame(maxWidth: .infinity)
        }
        .background(theme.colors.surfaceBase)
        .task { await model.run() }
        .task(id: model.draft.holidays.region?.countryCode) {
            await model.holidays.follow(model.draft.holidays.region?.countryCode)
        }
        .onChange(of: scenePhase) { Task { await model.refreshAuthorization() } }
        .alert(ScheduleStrings.saveFailedTitle, isPresented: hasFailed, presenting: model.saveFailure) { _ in
        } message: { message in
            Text(message)
        }
    }

    private var hasFailed: Binding<Bool> {
        Binding(get: { model.saveFailure != nil }, set: { if !$0 { model.saveFailure = nil } })
    }

    @ViewBuilder private var cards: some View {
        switch model.tab {
        case .workweek:
            WorkweekCard(model: model)
            OvertimeCard(model: model)
        case .breaks:
            AutomationCard(model: model)
            breaks
        case .holidays:
            HolidaysCard(model: model)
            if model.draft.holidays.region != nil {
                UpcomingHolidaysCard(model: model)
            }
        case .general:
            appearance
            NewEntriesCard(model: model)
            shortcuts
        }
    }
}

/// Breadcrumb, title and subtitle; Reset Defaults and Save Changes with the draft's state beside them (D1).
struct ScheduleHeader: View {
    @Environment(\.chronoTheme) private var theme
    let title: String
    let model: ScheduleScreenViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            titles
            actions
            notes
        }
    }

    private var titles: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(spacing: Spacing.sm) {
                Text(ScheduleStrings.preferences)
                    .foregroundStyle(theme.colors.textSecondary)
                Image(systemName: ScheduleSymbol.breadcrumb)
                    .foregroundStyle(theme.colors.textMuted)
                    .accessibilityHidden(true)
                Text(title)
                    .foregroundStyle(theme.colors.accentPrimary)
            }
            .chronoFont(.caption)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isStaticText)
            Text(title)
                .chronoFont(.sectionHeader)
                .foregroundStyle(theme.colors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(ScheduleStrings.subtitle)
                .chronoFont(.body)
                .foregroundStyle(theme.colors.textSecondary)
        }
    }

    private var actions: some View {
        HStack(spacing: Spacing.lg) {
            Button {
                model.resetDefaults()
            } label: {
                Label(ScheduleStrings.resetDefaults, systemImage: ScheduleSymbol.reset)
            }
            .buttonStyle(ChronoButtonStyle(.secondary))
            .accessibilityIdentifier(ScheduleAccessibilityID.reset)
            Button {
                Task { await model.save() }
            } label: {
                Label(ScheduleStrings.saveChanges, systemImage: ScheduleSymbol.save)
            }
            .buttonStyle(ChronoButtonStyle(.primary))
            .disabled(!model.canSave)
            .accessibilityIdentifier(ScheduleAccessibilityID.save)
            if model.hasUnsavedChanges {
                Text(ScheduleStrings.unsavedChanges)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.statusWarning)
                    .accessibilityIdentifier(ScheduleAccessibilityID.unsaved)
            }
        }
    }

    @ViewBuilder private var notes: some View {
        if model.isStoredUnreadable {
            note(ScheduleStrings.unreadable, theme.colors.statusDanger)
        }
        if let issue = model.issue {
            note(ScheduleStrings.issue(issue, calendar: model.calendar), theme.colors.statusDanger)
        }
        if model.announcesPermissionRequest {
            note(ScheduleStrings.willAskPermission, theme.colors.textSecondary)
        }
    }

    private func note(_ text: String, _ color: Color) -> some View {
        Text(text)
            .chronoFont(.caption)
            .foregroundStyle(color)
    }
}
