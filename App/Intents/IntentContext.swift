import AppIntents
import ChronoCore
import ChronoFeatures

/// What the intents run against. The composition root registers it once with `AppDependencyManager`, Apple's
/// injection point for intents (spec automation D9); the intents get it through `@Dependency`.
struct IntentContext: Sendable {
    let commands: AutomationCommands

    /// Runs `command`, turning a refusal into an error Shortcuts shows.
    func run(_ command: AutomationCommand) async throws -> AutomationOutcome {
        do {
            return try await commands.run(command)
        } catch {
            throw IntentFailure(message: AutomationNotifications.reason(error))
        }
    }
}

/// A refused command, in words from ChronoFeatures' String Catalog.
struct IntentFailure: Error, CustomLocalizedStringResourceConvertible {
    let message: String

    var localizedStringResource: LocalizedStringResource { "\(message)" }
}
