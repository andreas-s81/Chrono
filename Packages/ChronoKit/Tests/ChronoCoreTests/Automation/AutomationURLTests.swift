import ChronoCore
import Foundation
import Testing

private func parse(_ text: String) throws -> Result<AutomationCommand, AutomationURLError> {
    AutomationURL.parse(try #require(URL(string: text)))
}

@Suite("AutomationURL")
struct AutomationURLTests {
    @Test(
        "Each command without arguments",
        arguments: [
            ("chrono://stop", AutomationCommand.stop), ("chrono://pause", .pause), ("chrono://resume", .resume),
            ("chrono://toggle", .toggle), ("CHRONO://Stop", .stop), ("chrono:///toggle", .toggle),
        ])
    func plainCommands(text: String, expected: AutomationCommand) throws {
        #expect(try parse(text) == .success(expected))
    }

    @Test("Start with an encoded title and repeated tags")
    func start() throws {
        let result = try parse("chrono://start?title=Code%20review%20%26%20notes&tag=Dev&tag=ops")
        #expect(
            result == .success(.start(title: "Code review & notes", tags: [TagReference("Dev"), TagReference("ops")])))
    }

    @Test("Start without arguments, with an empty or blank title, or an empty tag starts untitled and untagged")
    func startEmpty() throws {
        let untitled = AutomationCommand.start(title: nil, tags: [])
        #expect(try parse("chrono://start") == .success(untitled))
        #expect(try parse("chrono://start?title=") == .success(untitled))
        #expect(try parse("chrono://start?title=%20%20&tag=") == .success(untitled))
        #expect(try parse("chrono://start?other=1") == .success(untitled))
    }

    @Test("A title over 500 characters is refused; 500 is allowed")
    func titleLength() throws {
        let limit = String(repeating: "a", count: 500)
        #expect(try parse("chrono://start?title=\(limit)") == .success(.start(title: limit, tags: [])))
        #expect(try parse("chrono://start?title=\(limit)a") == .failure(.titleTooLong))
    }

    @Test("An unknown command or another scheme is refused")
    func refused() throws {
        #expect(try parse("chrono://discard") == .failure(.unknownCommand("discard")))
        #expect(try parse("chrono://") == .failure(.unknownCommand("")))
        #expect(try parse("https://start") == .failure(.wrongScheme))
    }

    @Test(
        "A built URL parses back to its command",
        arguments: [
            AutomationCommand.start(title: "Plan Q1 & budget?", tags: [TagReference("Dev"), TagReference("x y")]),
            .start(title: nil, tags: []), .stop, .pause, .resume, .toggle,
        ])
    func roundTrip(command: AutomationCommand) throws {
        let url = try #require(AutomationURL.url(for: command))
        #expect(AutomationURL.parse(url) == .success(command))
    }

    @Test("A tag reference matches a name or short code, ignoring case and outer spaces")
    func tagReference() {
        let tag = Tag(name: "Deep Work", colorHex: "#ff6b35", sortOrder: 0, shortCode: "DW")
        #expect(TagReference("deep work").matches(tag))
        #expect(TagReference(" dw ").matches(tag))
        #expect(!TagReference("deep").matches(tag))
        #expect(!TagReference("dw").matches(Tag(name: "Other", colorHex: "#ff6b35", sortOrder: 1)))
    }
}
