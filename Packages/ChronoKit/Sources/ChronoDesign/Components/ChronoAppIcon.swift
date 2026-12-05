import AppKit
import SwiftUI

/// The app icon as an image, for the sidebar header (spec revision 2). It is the same artwork as the bundled
/// `AppIcon`, shipped in `ChronoDesign` so feature code and previews can draw it.
public struct ChronoAppIcon: View {
    /// The resource name of the icon image in the package bundle.
    public static let resourceName = "app-icon"
    /// The side length the header draws it at.
    public static let defaultSize: CGFloat = 20

    private let size: CGFloat

    public init(size: CGFloat = Self.defaultSize) {
        self.size = size
    }

    /// The icon from the package bundle, or `nil` if the resource is missing.
    public static var image: NSImage? {
        Bundle.module.url(forResource: resourceName, withExtension: "png").flatMap(NSImage.init(contentsOf:))
    }

    public var body: some View {
        Group {
            if let image = Self.image {
                Image(nsImage: image).resizable().interpolation(.high)
            } else {
                Color.clear
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)  // decorative: the app name is always next to it
    }
}

#Preview("ChronoAppIcon") {
    ThemePreviews {
        HStack(spacing: Spacing.lg) {
            ChronoAppIcon()
            ChronoAppIcon(size: 64)
        }
    }
}
