/// Launch-time options parsed from process arguments.
///
/// Arguments use the `-Key Value` form that Xcode schemes and XCUITest `launchArguments` pass.
public struct AppConfiguration: Sendable, Equatable {
    /// When true, the app keeps all data in memory and never touches the user's database.
    /// UI tests launch with `-ChronoInMemoryStore YES`.
    public let usesInMemoryStore: Bool

    public init(arguments: [String]) {
        usesInMemoryStore = Self.flag("-ChronoInMemoryStore", in: arguments)
    }

    private static func flag(_ name: String, in arguments: [String]) -> Bool {
        guard let index = arguments.firstIndex(of: name), arguments.indices.contains(index + 1) else {
            return false
        }
        return ["yes", "true", "1"].contains(arguments[index + 1].lowercased())
    }
}
