import SwiftUI

/// Shows `content` once per theme, each on its own `surfaceBase` canvas, for `#Preview`s (NFR AR10) and the
/// gallery. Public so feature previews show both themes the same way.
public struct ThemePreviews<Content: View>: View {
    private let content: () -> Content

    public init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(ThemeID.allCases, id: \.self) { id in
                let theme = ChronoTheme.theme(for: id)
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    content()
                }
                .padding(Spacing.xxxl)
                .frame(maxHeight: .infinity, alignment: .top)
                .background(theme.colors.surfaceBase)
                .chronoTheme(theme)
            }
        }
        .task { ChronoFonts.register() }
    }
}
