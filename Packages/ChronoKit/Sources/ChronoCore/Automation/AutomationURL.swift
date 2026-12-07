import Foundation

/// Why a `chrono://` URL was refused (spec automation D10). Nothing was changed.
public enum AutomationURLError: Error, Sendable, Equatable {
    /// Not a `chrono:` URL.
    case wrongScheme
    /// The command after `chrono://` is not one Chrono knows.
    case unknownCommand(String)
    /// A title longer than an entry may have.
    case titleTooLong
}

/// The `chrono://` URL scheme: `chrono://start?title=…&tag=…`, `chrono://stop`, `chrono://pause`, `chrono://resume`
/// and `chrono://toggle` (spec automation D10). Pure; the app delegate hands URLs here.
public enum AutomationURL {
    /// The scheme registered in the app's Info.plist.
    public static let scheme = "chrono"

    /// The query names `start` reads; any other query item is ignored.
    enum Query {
        static let title = "title"
        static let tag = "tag"
    }

    enum Command: String, CaseIterable {
        case start, stop, pause, resume, toggle
    }

    /// The command `url` asks for, or why it is refused.
    public static func parse(_ url: URL) -> Result<AutomationCommand, AutomationURLError> {
        guard url.scheme?.lowercased() == scheme,
            let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        else { return .failure(.wrongScheme) }
        let host = components.host ?? ""
        let name = (host.isEmpty ? components.path : host).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let command = Command(rawValue: name.lowercased()) else { return .failure(.unknownCommand(name)) }
        switch command {
        case .start: return start(components.queryItems ?? [])
        case .stop: return .success(.stop)
        case .pause: return .success(.pause)
        case .resume: return .success(.resume)
        case .toggle: return .success(.toggle)
        }
    }

    /// A `chrono://` URL for `command`: what the parser reads back.
    public static func url(for command: AutomationCommand) -> URL? {
        var components = URLComponents()
        components.scheme = scheme
        switch command {
        case .start(let title, let tags):
            components.host = Command.start.rawValue
            let items =
                (title.map { [URLQueryItem(name: Query.title, value: $0)] } ?? [])
                + tags.map { URLQueryItem(name: Query.tag, value: $0.text) }
            components.queryItems = items.isEmpty ? nil : items
        case .stop: components.host = Command.stop.rawValue
        case .pause: components.host = Command.pause.rawValue
        case .resume: components.host = Command.resume.rawValue
        case .toggle: components.host = Command.toggle.rawValue
        }
        return components.url
    }

    private static func start(_ items: [URLQueryItem]) -> Result<AutomationCommand, AutomationURLError> {
        let title = items.last { $0.name == Query.title }?.value?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let title, title.count > TimeEntry.maximumTitleLength { return .failure(.titleTooLong) }
        let tags = items.filter { $0.name == Query.tag }.compactMap(\.value).filter { !$0.isEmpty }
            .map(TagReference.init)
        return .success(.start(title: title?.isEmpty == false ? title : nil, tags: tags))
    }
}
