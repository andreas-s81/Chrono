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

    /// Hours and minutes, as on KPI cards and tag cards: `5h 24m`, `18h`, `536h 45m`. Zero units are left out,
    /// and seconds are dropped (floored).
    public static let compact = Duration.UnitsFormatStyle(
        allowedUnits: [.hours, .minutes], width: .narrow, fractionalPart: .hide(rounded: .down))

    /// Sidebar hours (spec tags D14): whole hours from 1 h on (`18h`), minutes below (`45m`), `0h` for nothing.
    /// Always floored, so a row never shows time that isn't logged yet.
    public static let hoursCompact = HoursCompactFormatStyle(width: .narrow)

    /// `hoursCompact` with the unit spelled out (`18 hours`), for accessibility labels.
    public static let hoursSpoken = HoursCompactFormatStyle(width: .wide)

    /// A target in hours with one decimal: `18.0h`, `37.5h` (spec tags, the table and the sheet's preview).
    public static let targetHours = Duration.UnitsFormatStyle(
        allowedUnits: [.hours], width: .narrow, maximumUnitCount: 1, fractionalPart: .show(length: 1))

    /// Hours with one decimal: `8.0h` (spec schedule). The same shape as a target.
    public static let decimalHours = targetHours

    /// The overtime ledger's hours with two decimals (spec analytics D23): `162.50`.
    public static let ledgerHours = LedgerHoursFormatStyle(signed: false, unit: false)

    /// A ledger difference, signed: `+2.50`, `-3.00`, `0.00`.
    public static let ledgerOvertime = LedgerHoursFormatStyle(signed: true, unit: false)

    /// The overtime total, signed and with its unit (spec analytics D20): `+37.33h`.
    public static let overtimeTotal = LedgerHoursFormatStyle(signed: true, unit: true)

    /// Minutes alone, as on the break rhythm tiles: `50m`.
    public static let compactMinutes = Duration.UnitsFormatStyle(
        allowedUnits: [.minutes], width: .narrow, fractionalPart: .hide(rounded: .down))

    /// Hours and two-digit minutes, both always shown: `40h 00m`, `8h 00m` (the capacity summary).
    public static let hoursAndMinutes = HoursAndMinutesFormatStyle()

    /// `05:24`: hours and minutes as a clock shows them, for the tracker's "Logged Today".
    public static let hoursMinutesClock = Duration.TimeFormatStyle(
        pattern: .hourMinute(padHourToLength: hourDigits, roundSeconds: .down))
}

/// `DurationFormat.hoursAndMinutes`: the units format pads hours and minutes alike, so they are formatted apart.
public struct HoursAndMinutesFormatStyle: FormatStyle, Sendable {
    private var locale = Locale.autoupdatingCurrent

    /// Formats with `locale` instead of the user's.
    public func locale(_ locale: Locale) -> HoursAndMinutesFormatStyle {
        var copy = self
        copy.locale = locale
        return copy
    }

    public func format(_ value: Duration) -> String {
        let hours = value.wholeMinutes / Duration.hours(1).wholeMinutes
        let minutes = Duration.minutes(value.wholeMinutes % Duration.hours(1).wholeMinutes)
        let hourStyle = Duration.UnitsFormatStyle(
            allowedUnits: [.hours], width: .narrow, zeroValueUnits: .show(length: 1))
        let minuteStyle = Duration.UnitsFormatStyle(
            allowedUnits: [.minutes], width: .narrow, zeroValueUnits: .show(length: Self.minuteDigits))
        return [
            Duration.hours(hours).formatted(hourStyle.locale(locale)), minutes.formatted(minuteStyle.locale(locale)),
        ]
        .joined(separator: " ")
    }

    private static let minuteDigits = 2
}

/// `DurationFormat.hoursCompact`. Picks hours or minutes by size, then delegates to `Duration.UnitsFormatStyle`.
public struct HoursCompactFormatStyle: FormatStyle, Sendable {
    private let width: Duration.UnitsFormatStyle.UnitWidth
    private var locale = Locale.autoupdatingCurrent

    init(width: Duration.UnitsFormatStyle.UnitWidth) {
        self.width = width
    }

    /// Formats with `locale` instead of the user's.
    public func locale(_ locale: Locale) -> HoursCompactFormatStyle {
        var copy = self
        copy.locale = locale
        return copy
    }

    /// `value` as `18h`, `45m` or `0h`.
    public func format(_ value: Duration) -> String {
        let unit: Duration.UnitsFormatStyle.Unit = value >= .hours(1) || value <= .zero ? .hours : .minutes
        let style = Duration.UnitsFormatStyle(
            allowedUnits: [unit], width: width, maximumUnitCount: 1, fractionalPart: .hide(rounded: .down))
        return value.formatted(style.locale(locale))
    }
}

/// Hours with two decimals, rounded half away from zero, the separator from the locale (spec analytics D20, D23).
/// `signed` puts a `+` on time above zero; nothing that rounds to zero carries a sign.
public struct LedgerHoursFormatStyle: FormatStyle, Sendable {
    public let signed: Bool
    public let unit: Bool
    private var locale = Locale.autoupdatingCurrent

    public init(signed: Bool, unit: Bool) {
        self.signed = signed
        self.unit = unit
    }

    /// Formats with `locale` instead of the user's.
    public func locale(_ locale: Locale) -> LedgerHoursFormatStyle {
        var copy = self
        copy.locale = locale
        return copy
    }

    public func format(_ value: Duration) -> String {
        // Rounded first, so -0.001 h reads 0.00, not -0.00.
        let scale = Self.scale
        let rounded = ((value / .hours(1)) * scale).rounded(.toNearestOrAwayFromZero) / scale
        let hours = rounded == 0 ? 0 : rounded  // -0.0 would print a sign
        let number = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(Self.fractionDigits))
            .sign(strategy: signed && hours != 0 ? .always() : .automatic)
            .locale(locale)
        guard unit else { return hours.formatted(number) }
        return Measurement(value: hours, unit: UnitDuration.hours)
            .formatted(.measurement(width: .narrow, usage: .asProvided, numberFormatStyle: number).locale(locale))
    }

    private static let fractionDigits = 2
    private static let scale = pow(10, Double(fractionDigits))
}
