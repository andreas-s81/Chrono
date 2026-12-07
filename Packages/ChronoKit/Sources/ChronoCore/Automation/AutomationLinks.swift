import Foundation
import os

/// Opens `chrono://` URLs (spec automation D10): runs the command, or posts a notification saying why nothing
/// happened, because a URL has no other way to answer.
public struct AutomationLinks: Sendable {
    private let commands: AutomationCommands
    private let nudges: any NudgeCenter
    private let logger = LogCategory.automation.logger

    public init(commands: AutomationCommands, nudges: any NudgeCenter) {
        self.commands = commands
        self.nudges = nudges
    }

    public func open(_ url: URL) async {
        switch AutomationURL.parse(url) {
        case .failure(let error):
            logger.notice("Refused a link: \(String(describing: error), privacy: .public)")
            await nudges.reportRefused(.url(error))
        case .success(let command):
            do {
                _ = try await commands.run(command)
            } catch {
                logger.notice("A link's command was refused: \(String(describing: error), privacy: .public)")
                await nudges.reportRefused(.command(error))
            }
        }
    }
}
