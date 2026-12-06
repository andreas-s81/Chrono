import CoreGraphics

/// Where the menu-bar panel goes: centred under its status item and kept on screen.
public enum PanelPlacement {
    /// The panel's bottom-left corner. `anchor` is the item and `screen` the visible frame, both in screen
    /// coordinates, which start at the bottom left.
    public static func origin(under anchor: CGRect, size: CGSize, within screen: CGRect, gap: CGFloat) -> CGPoint {
        let leftmost = screen.minX + gap
        let rightmost = max(leftmost, screen.maxX - size.width - gap)
        let x = min(max(anchor.midX - size.width / 2, leftmost), rightmost)
        let y = max(anchor.minY - gap - size.height, screen.minY)
        return CGPoint(x: x, y: y)
    }
}
