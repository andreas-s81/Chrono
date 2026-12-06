import Foundation

extension Date {
    /// How many parts of a second a store keeps: times are stored to the millisecond (SQLite text dates).
    private static let storedPartsPerSecond: Double = 1_000
    /// Where in its millisecond a handed-out time sits: a tenth of the way in. Far above floating-point noise, so the
    /// store's cut always lands on this millisecond; far below the half that `Duration.between` rounds at, so the
    /// time and its stored value are never a millisecond apart.
    private static let offsetIntoPart = 0.1

    /// This moment at the start of its millisecond, plus a tenth of one (spec timer-core D6). A store keeps a time by
    /// cutting it to the millisecond; from here that cut is always this millisecond, so span and active time are the
    /// same before and after saving.
    public var atStoredMillisecond: Date {
        let parts = (timeIntervalSince1970 * Self.storedPartsPerSecond).rounded(.down)
        return Date(timeIntervalSince1970: (parts + Self.offsetIntoPart) / Self.storedPartsPerSecond)
    }
}
