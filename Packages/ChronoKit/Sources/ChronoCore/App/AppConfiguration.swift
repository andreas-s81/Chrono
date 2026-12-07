import Foundation

/// Launch-time options parsed from process arguments.
///
/// Arguments use the `-Key Value` form that Xcode schemes and XCUITest `launchArguments` pass.
public struct AppConfiguration: Sendable, Equatable {
    /// When true, the app keeps all data in memory and never touches the user's database.
    /// UI tests launch with `-ChronoInMemoryStore YES`.
    public let usesInMemoryStore: Bool

    /// Start with a session this many minutes old, so a UI test can log one without waiting out the minimum
    /// (spec tracker). Only ever honoured together with the in-memory store.
    public let seedSessionMinutes: Int?

    /// Open the menu-bar panel as soon as it exists, so a UI test can reach it: XCUITest cannot see the app's own
    /// status item (spec menu-bar). Only honoured together with the in-memory store.
    public let opensMenuBarPanel: Bool

    /// The local time the clock starts at, from `-ChronoClockStart 2026-11-11T10:02`, so a UI test runs on the
    /// same weekday and minute every time (spec foundation "Testing Strategy"). Only honoured together with the
    /// in-memory store.
    public let clockStart: DateComponents?

    /// A URL handed to the `chrono://` handler at launch, from `-ChronoOpenURL chrono://start?title=Review`: XCUITest
    /// cannot open a custom scheme reliably (spec automation D15). Only honoured together with the in-memory store.
    public let openURL: URL?

    public init(arguments: [String]) {
        usesInMemoryStore = Self.flag("-ChronoInMemoryStore", in: arguments)
        let seed = Self.value("-ChronoSeedSessionMinutes", in: arguments).flatMap(Int.init)
        seedSessionMinutes = usesInMemoryStore ? seed.flatMap { $0 > 0 ? $0 : nil } : nil
        opensMenuBarPanel = usesInMemoryStore && Self.flag("-ChronoOpenMenuBarPanel", in: arguments)
        clockStart = usesInMemoryStore ? Self.value("-ChronoClockStart", in: arguments).flatMap(Self.localTime) : nil
        openURL = usesInMemoryStore ? Self.value("-ChronoOpenURL", in: arguments).flatMap { URL(string: $0) } : nil
    }

    /// "2026-11-11T10:02" as year, month, day, hour and minute; anything else is ignored.
    private static func localTime(_ text: String) -> DateComponents? {
        let fields = text.split(whereSeparator: { "-T:".contains($0) })
        let numbers = fields.compactMap { Int($0) }
        guard fields.count == localTimeFields, numbers.count == localTimeFields else { return nil }
        let time = DateComponents(
            calendar: Calendar(identifier: .gregorian), year: numbers[0], month: numbers[1], day: numbers[2],
            hour: numbers[3], minute: numbers[4])
        return time.isValidDate ? time : nil
    }

    private static let localTimeFields = 5

    private static func flag(_ name: String, in arguments: [String]) -> Bool {
        value(name, in: arguments).map { ["yes", "true", "1"].contains($0.lowercased()) } ?? false
    }

    private static func value(_ name: String, in arguments: [String]) -> String? {
        guard let index = arguments.firstIndex(of: name), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }
}
