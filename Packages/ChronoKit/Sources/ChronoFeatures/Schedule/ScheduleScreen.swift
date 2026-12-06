import ChronoCore
import ChronoDesign
import SwiftUI

extension ScheduleScreen where Extra == EmptyView {
    public init(model: ScheduleScreenViewModel, title: String) {
        self.init(model: model, title: title) { EmptyView() }
    }
}

/// The screen's widths. Outside the view, because a generic type can't hold static values.
private enum ScheduleLayout {
    static let twoColumnWidth: CGFloat = 860
    static let sideWidth: CGFloat = 340
}

/// The Schedule & Workweek screen (spec schedule "Screens"): header, then the workweek and automation cards beside
/// the holiday and capacity cards, one column when the window is narrow.
public struct ScheduleScreen<Extra: View>: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.scenePhase) private var scenePhase
    @Bindable private var model: ScheduleScreenViewModel
    private let title: String
    private let extra: Extra
    @State private var isWide = true

    /// `title` is the route's screen title, passed in by the composition root; `extra` is a card another module adds
    /// at the end of the side column.
    public init(model: ScheduleScreenViewModel, title: String, @ViewBuilder extra: () -> Extra) {
        self.model = model
        self.title = title
        self.extra = extra()
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xxl) {
                ScheduleHeader(title: title, model: model)
                columns
            }
            .padding(Spacing.huge)
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: Bool.self) {
                $0.size.width >= ScheduleLayout.twoColumnWidth
            } action: {
                isWide = $0
            }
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

    private var columns: some View {
        let layout =
            isWide
            ? AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.xl))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xl))
        return layout {
            VStack(spacing: Spacing.xl) {
                WorkweekCard(model: model)
                AutomationCard(model: model)
                NewEntriesCard(model: model)
                OvertimeCard(model: model)
            }
            VStack(spacing: Spacing.xl) {
                HolidaysCard(model: model)
                DaysOffCard(model: model.daysOff)
                CapacityCard(summary: model.capacity, calendar: model.calendar)
                extra
            }
            .frame(width: isWide ? ScheduleLayout.sideWidth : nil)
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
