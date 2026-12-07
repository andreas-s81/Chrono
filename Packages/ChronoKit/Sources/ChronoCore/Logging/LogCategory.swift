import os

/// Chrono's log subsystem and one category per module id (spec foundation, NFR MN4 and QA9). Every `Logger` in
/// the app is made here, so the subsystem string exists once.
public enum LogCategory: String, CaseIterable, Sendable {
    case app
    case persistence
    case design
    case shell
    case timer
    case tags
    case schedule
    case tracker
    case menuBar = "menu-bar"
    case timeline
    case analytics
    case portability = "data-portability"
    case automation

    /// The bundle identifier, which `/usr/bin/log show --predicate 'subsystem == "local.chrono.Chrono"'` filters on.
    public static let subsystem = "local.chrono.Chrono"

    /// A logger for this category.
    public var logger: Logger { Logger(subsystem: Self.subsystem, category: rawValue) }
}
