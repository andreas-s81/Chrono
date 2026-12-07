import ChronoDesign
import SwiftUI

/// Notifications are turned off for Chrono: says so, with a button to the system settings that turn them back on.
struct NotificationsOffRow: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.openURL) private var openURL

    /// System Settings › Notifications.
    private static let notificationSettings = "x-apple.systempreferences:com.apple.Notifications-Settings.extension"

    var body: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: ScheduleSymbol.warning)
                .foregroundStyle(theme.colors.statusWarning)
                .accessibilityHidden(true)
            Text(ScheduleStrings.notificationsOff)
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.textPrimary)
            Spacer(minLength: Spacing.md)
            Button(ScheduleStrings.openSettings) {
                if let url = URL(string: Self.notificationSettings) { openURL(url) }
            }
            .buttonStyle(ChronoButtonStyle(.secondary, shape: .rounded))
        }
    }
}
