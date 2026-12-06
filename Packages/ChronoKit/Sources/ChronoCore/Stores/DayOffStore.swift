/// Days marked as days off (spec schedule D29): vacation, sick days and time off in lieu. `schedule` owns the rules;
/// `timeline` and the Schedule screen own the UI.
public protocol DayOffStore: Sendable {
    /// The markers in `range`.
    func daysOff(in range: ClosedRange<DayKey>) async throws -> [DayKey: DayOffKind]
    /// Marks every day of `days` with `kind`, replacing an earlier marker; `nil` removes the markers. One
    /// transaction: all of them or none.
    func setDaysOff(_ kind: DayOffKind?, for days: [DayKey]) async throws
    /// Emits the markers immediately, then after every change to them.
    func observeDaysOff(in range: ClosedRange<DayKey>) -> AsyncThrowingStream<[DayKey: DayOffKind], any Error>
}
