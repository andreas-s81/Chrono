import Foundation

/// The balance as the analytics Overtime card and report show it (spec analytics D20–D25, schedule D25).
public struct OvertimeReport: Equatable, Sendable {
    /// Seed plus logged minus target over the counted days.
    public let total: Duration
    /// Overtime from before Chrono.
    public let seed: Duration
    public let breakdown: OvertimeBreakdown
    /// The last counted day (yesterday); `nil` before any day is counted.
    public let through: DayKey?
    /// Each counted day's logged time and target.
    public let tallies: [DayKey: OvertimeTally]

    public init(
        total: Duration, seed: Duration, breakdown: OvertimeBreakdown, through: DayKey?,
        tallies: [DayKey: OvertimeTally]
    ) {
        self.total = total
        self.seed = seed
        self.breakdown = breakdown
        self.through = through
        self.tallies = tallies
    }

    public static let empty = OvertimeReport(total: .zero, seed: .zero, breakdown: .empty, through: nil, tallies: [:])
}
