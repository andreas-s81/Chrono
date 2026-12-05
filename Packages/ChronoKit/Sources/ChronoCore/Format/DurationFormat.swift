import Foundation

/// Chrono's named duration formats (spec foundation, NFR MN6). Views format through these, never by hand.
public enum DurationFormat {
    /// Two-digit hours, as in the hero clock's `01:42:21`. Longer sessions grow to three digits.
    private static let hourDigits = 2

    /// `HH:MM:SS` for a running or committed timer: `01:42:21`, and `25:03:07` past a day (hours never wrap).
    ///
    /// Fractions of a second are floored, so the clock never shows a second the committed entry won't have
    /// (spec timer-core, D6).
    public static let clock = Duration.TimeFormatStyle(
        pattern: .hourMinuteSecond(padHourToLength: hourDigits, roundFractionalSeconds: .down))
}
