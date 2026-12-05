import ChronoDesign
import SwiftUI

/// The main window's sidebar (spec "Sidebar"): Workspace, the module sections, System, and the module footer
/// pinned to the bottom. The order matches `ShellContent.sidebarLayout`.
///
/// Rows are buttons rather than a `List` selection, because a `List` draws the system selection highlight
/// instead of the design's token-styled row.
struct SidebarView: View {
    @Environment(\.chronoTheme) private var theme
    let selectedRoute: ShellRoute
    let content: ShellContent
    let select: (ShellRoute) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    routeGroup(.workspace)
                    ForEach(content.sidebarSections) { section in
                        VStack(alignment: .leading, spacing: Spacing.xs) {
                            SidebarOverline(title: section.title)
                            section.content()
                        }
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("sidebar.section.\(section.id)")
                    }
                    routeGroup(.system)
                }
                .padding(Spacing.lg)
            }
            .scrollIndicators(.never)
            if let footer = content.sidebarFooter {
                footer()
                    .padding(Spacing.lg)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("sidebar.footer")
            }
        }
        .background(theme.colors.surfaceLow)
        .accessibilityIdentifier("sidebar")
    }

    private func routeGroup(_ section: ShellSection) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            SidebarOverline(title: section.title)
            ForEach(section.routes) { route in
                SidebarRow(
                    route: route,
                    isSelected: route == selectedRoute,
                    leadingIndicator: content.leadingIndicators[route],
                    badge: content.badges[route]
                ) { select(route) }
            }
        }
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
            .padding(.bottom, Spacing.xs)
            .accessibilityAddTraits(.isHeader)
    }
}

/// One route in the sidebar: symbol (or a module's indicator), title, a module's badge and the shortcut keycap.
struct SidebarRow: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false
    let route: ShellRoute
    let isSelected: Bool
    /// Replaces the route's symbol, such as the recording dot.
    var leadingIndicator: (() -> AnyView)?
    /// Shown before the keycap, such as the tag count.
    var badge: (() -> AnyView)?
    let action: () -> Void

    var body: some View {
        let colors = theme.colors
        let shape = RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
        Button(action: action) {
            HStack(spacing: Spacing.md) {
                Group {
                    if let leadingIndicator {
                        leadingIndicator()
                    } else {
                        Image(systemName: route.symbol)
                            .foregroundStyle(isSelected ? colors.accentPrimary : colors.textMuted)
                    }
                }
                .frame(width: Spacing.xl)
                Text(route.title)
                    .chronoFont(.bodyEmphasis)
                    .lineLimit(1)
                Spacer(minLength: Spacing.xs)
                if let badge {
                    badge()
                }
                if let keycap = route.keycap {
                    Keycap(keycap)
                }
            }
            .foregroundStyle(isSelected ? colors.textPrimary : colors.textSecondary)
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
            .background {
                if isSelected {
                    shape.fill(colors.surfaceContainer)
                    shape.strokeBorder(colors.borderSubtle, lineWidth: 1)
                } else if isHovered {
                    shape.fill(colors.surfaceHigh.opacity(0.6))
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(Motion.animation(Motion.standard, reduceMotion: reduceMotion)) { isHovered = hovering }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(route.title)
        .accessibilityHint(route.accessibilityHint ?? "")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("sidebar.\(route.rawValue)")
    }
}
