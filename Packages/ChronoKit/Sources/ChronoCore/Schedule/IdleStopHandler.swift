import Foundation

/// Carries out "Stop at 18:30", the idle prompt's answer after a night away (spec automation D6). Implemented by
/// `AutomationCommands`, so `schedule` does not depend on `automation`; it may ask about lunch before logging.
public protocol IdleStopHandler: Sendable {
    /// Logs the session that started at `expecting`, ending at `end`.
    func stopAtIdle(_ end: Date, expecting: Date) async
}
