import SwiftUI

/// Shows `content` once per theme, each on its own `surfaceBase` canvas, for `#Preview`s and the gallery.
struct ThemePreviews<Content: View>: View {
    private let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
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
