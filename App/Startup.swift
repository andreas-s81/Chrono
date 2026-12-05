import ChronoCore
import ChronoData
import ChronoFeatures
import ChronoSystem
import Foundation

/// Outcome of opening the database at launch.
enum Startup {
    case ready(AppDependencies)
    case failed(StartupFailure)

    /// Opens the on-disk database (or an in-memory one for `-ChronoInMemoryStore YES`).
    @MainActor
    static func open(_ configuration: AppConfiguration) -> Startup {
        let time = SystemTimeSource()
        do {
            let database =
                configuration.usesInMemoryStore
                ? try AppDatabase.inMemory()
                : try AppDatabase.onDisk(at: databaseURL())
            let stores = database.stores(time: time)
            let defaults = userDefaults(configuration)
            let shell = RootViewModel(settings: stores.settings, defaults: defaults)
            let days = SystemDayChangeSource()
            // One timer for the whole app: every screen that starts or stops a session goes through it.
            let timer = TimerService(activeSession: stores.activeSession, time: time)
            let tags = TagsDependencies(
                screen: TagsScreenViewModel(
                    stores: stores, timer: timer, days: days, time: time, calendar: .autoupdatingCurrent,
                    defaults: defaults),
                sidebar: TagsSidebarViewModel(stores: stores, days: days, time: time, calendar: .autoupdatingCurrent))
            ShellWiring.registerActions(shell: shell, tags: tags)
            return .ready(
                AppDependencies(
                    database: database, stores: stores, time: time, shell: shell, timer: timer, tags: tags))
        } catch let PersistenceError.storageUnavailable(path, underlying) {
            return .failed(StartupFailure(path: path, underlying: underlying))
        } catch {
            return .failed(StartupFailure(path: "Application Support/Chrono", underlying: String(describing: error)))
        }
    }

    /// The window and menu state, shared by `RootView` and `ShellCommands`. `nil` when startup failed, which
    /// disables every Chrono command.
    var shell: RootViewModel? {
        guard case .ready(let dependencies) = self else { return nil }
        return dependencies.shell
    }

    /// The app's defaults, for window and UI state. An in-memory launch (UI tests) gets a suite of its own,
    /// emptied at every launch, so it neither reads nor changes the real app's remembered state.
    private static func userDefaults(_ configuration: AppConfiguration) -> UserDefaults {
        guard configuration.usesInMemoryStore, let scratch = UserDefaults(suiteName: inMemoryDefaultsSuite) else {
            return .standard
        }
        scratch.removePersistentDomain(forName: inMemoryDefaultsSuite)
        return scratch
    }

    private static let inMemoryDefaultsSuite = "local.chrono.Chrono.inMemory"

    /// `Application Support/Chrono/chrono.sqlite` inside the sandbox container.
    private static func databaseURL() throws -> URL {
        try FileManager.default
            .url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appending(path: "Chrono/chrono.sqlite")
    }
}

/// Everything the app wires together once at launch.
struct AppDependencies {
    let database: AppDatabase
    let stores: Stores
    /// The one clock: the stores stamp rows with it, and views read "now" from it.
    let time: any TimeSource
    let shell: RootViewModel
    let timer: TimerService
    let tags: TagsDependencies
}

/// The tags module's view models. One instance each, so their state survives the views being redrawn.
struct TagsDependencies {
    let screen: TagsScreenViewModel
    /// The PROJECTS & TAGS list in the sidebar.
    let sidebar: TagsSidebarViewModel
}
