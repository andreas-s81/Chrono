import ChronoDesign
import SwiftUI

/// The main window's sidebar (spec "Sidebar"): header, Workspace, Projects & Tags, Preferences, and the module
/// footer pinned to the bottom, in the order of `ShellContent.sidebarLayout`.
///
/// Rows are buttons rather than a `List` selection, because a `List` draws the system selection highlight
/// instead of the design's token-styled row.
struct SidebarView: View {
    @Environment(\.chronoTheme) private var theme
    let selectedRoute: ShellRoute
    let content: ShellContent
    /// Whether the `+` next to PROJECTS & TAGS is enabled.
    let canAddTag: Bool
    let select: (ShellRoute) -> Void
    let addTag: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    ForEach(content.sidebarLayout.filter { $0 != .footer }, id: \.self, content: item)
                }
                .padding(Spacing.lg)
            }
            .scrollIndicators(.never)
            if let footer = content.sidebarFooter {
                footer()
                    .padding(Spacing.lg)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier(ShellAccessibilityID.sidebarFooter)
            }
        }
        .background(theme.colors.surfaceLow)
        // One named container, so the split view's column wrapper holds a single named child (the audit exemption).
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(ShellAccessibilityID.sidebar)
    }

    @ViewBuilder
    private func item(_ item: SidebarItem) -> some View {
        switch item {
        case .header:
            SidebarHeader()
        case .overline(let group):
            SidebarOverline(title: group.title)
        case .route(let route):
            SidebarRow(
                route: route, isSelected: route == selectedRoute, leadingIndicator: content.leadingIndicators[route]
            ) { select(route) }
        case .projectsHeader:
            ProjectsHeader(
                isSelected: selectedRoute == .tags, canAddTag: canAddTag, select: { select(.tags) }, addTag: addTag)
        case .projectsList:
            content.projectsList.map { list in
                list()
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier(ShellAccessibilityID.projectsList)
            }
        case .footer:
            EmptyView()  // drawn below the scroll view, pinned to the bottom
        }
    }
}

/// The app icon and name at the top of the sidebar.
struct SidebarHeader: View {
    @Environment(\.chronoTheme) private var theme

    var body: some View {
        HStack(spacing: Spacing.md) {
            ChronoAppIcon(size: SidebarLayout.appIconSize)
            // The icon is hidden, so the element is the name alone: one that spanned the icon too would be judged
            // for contrast over the icon's pixels.
            Text(ShellStrings.appName)
                .chronoFont(.bodyEmphasis)
                .foregroundStyle(theme.colors.textPrimary)
                .accessibilityIdentifier(ShellAccessibilityID.sidebarHeader)
        }
        .padding(.horizontal, Spacing.md)
        .padding(.bottom, Spacing.md)
    }
}

/// An upper-cased group title such as "WORKSPACE".
struct SidebarOverline: View {
    @Environment(\.chronoTheme) private var theme
    let title: String

    var body: some View {
        Text(title)
            .chronoFont(.label)
            .foregroundStyle(theme.colors.textMuted)
            .padding(.horizontal, Spacing.md)
            .padding(.top, Spacing.lg)
            .padding(.bottom, Spacing.xs)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The PROJECTS & TAGS header: the overline is a button to the tags screen, with a `+` to create a tag.
struct ProjectsHeader: View {
    @Environment(\.chronoTheme) private var theme
    let isSelected: Bool
    let canAddTag: Bool
    let select: () -> Void
    let addTag: () -> Void

    var body: some View {
        HStack(spacing: Spacing.xs) {
            Button(action: select) {
                Text(SidebarGroup.projects.title)
                    .chronoFont(.label)
                    .foregroundStyle(isSelected ? theme.colors.accentPrimary : theme.colors.textMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(ShellRoute.tags.screenTitle)
            .accessibilityHint(ShellRoute.tags.accessibilityHint ?? "")
            .accessibilityAddTraits(isSelected ? [.isButton, .isHeader, .isSelected] : [.isButton, .isHeader])
            .accessibilityIdentifier(ShellAccessibilityID.sidebarRow(.tags))
            Button(ShellStrings.newTag, systemImage: ShellSymbol.newTag, action: addTag)
                .buttonStyle(.chronoIcon(size: .compact))
                .disabled(!canAddTag)
                .help(ShellStrings.newTag)
                .accessibilityIdentifier(ShellAccessibilityID.newTag)
        }
        .padding(.leading, Spacing.md)
        .padding(.top, Spacing.lg)
        .padding(.bottom, Spacing.xxs)
    }
}

/// One route in the sidebar: symbol (or a module's indicator), sidebar title and the shortcut keycap.
struct SidebarRow: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false
    let route: ShellRoute
    let isSelected: Bool
    /// Replaces the route's symbol, such as the recording dot.
    var leadingIndicator: (() -> AnyView)?
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
        Button(action: action) {
            HStack(spacing: Spacing.md) {
                leading.frame(width: Spacing.xl)
                Text(route.sidebarTitle)
                    .chronoFont(.bodyEmphasis)
                    .lineLimit(1)
                Spacer(minLength: Spacing.xs)
                if let keycap = route.keycap {
                    Keycap(keycap)
                }
            }
            .foregroundStyle(isSelected ? theme.colors.textPrimary : theme.colors.textSecondary)
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
            .background { background(shape) }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(Motion.animation(Motion.standard, reduceMotion: reduceMotion)) { isHovered = hovering }
        }
        // No `accessibilityElement(children: .ignore)`: it would drop the button's press action.
        .accessibilityLabel(route.screenTitle)
        .accessibilityHint(route.accessibilityHint ?? "")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(ShellAccessibilityID.sidebarRow(route))
    }

    @ViewBuilder private var leading: some View {
        if let leadingIndicator {
            leadingIndicator()
        } else {
            Image(systemName: route.symbol)
                .foregroundStyle(isSelected ? theme.colors.accentPrimary : theme.colors.textMuted)
        }
    }

    @ViewBuilder
    private func background(_ shape: RoundedRectangle) -> some View {
        if isSelected {
            shape.fill(theme.colors.surfaceContainer)
            shape.strokeBorder(theme.colors.borderSubtle, lineWidth: 1)
        } else if isHovered {
            shape.fill(theme.colors.surfaceHigh.opacity(Opacity.hover))
        }
    }
}
