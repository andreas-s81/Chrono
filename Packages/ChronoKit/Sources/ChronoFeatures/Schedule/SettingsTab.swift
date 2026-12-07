/// The Settings screen's tabs (spec schedule "Screens"), in order. The chosen tab lives in the screen's view model, so
/// it survives leaving the screen.
public enum SettingsTab: String, CaseIterable, Sendable {
    case workweek, breaks, holidays, general
}
