import ChronoCore
import ChronoData
import ChronoDesign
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
        let time = clock(configuration)
        do {
            let database: AppDatabase
            let folders: BackupFolders
            var notice: RestoreNotice?
            if configuration.usesInMemoryStore {
                database = try AppDatabase.inMemory()
                folders = BackupFolders.inMemory()
            } else {
                let url = try databaseURL()
                folders = BackupFolders.onDisk(beside: url)
                // A staged restore is applied before anything opens the database (spec data-portability D6).
                let launch = try AppDatabase.launch(at: url, backups: folders.backups, now: time.now)
                notice = PortabilityWiring.notice(for: launch.restore)
                database = launch.database
            }
            return .ready(
                assemble(
                    database: database, time: time, configuration: configuration, folders: folders, notice: notice))
        } catch let PersistenceError.storageUnavailable(path, underlying) {
            return .failed(StartupFailure(path: path, underlying: underlying))
        } catch {
            return .failed(StartupFailure(path: "Application Support/Chrono", underlying: String(describing: error)))
        }
    }

    /// The system clock, or for a UI test one that starts at `-ChronoClockStart` and runs on from there.
    private static func clock(_ configuration: AppConfiguration) -> any TimeSource {
        let system = SystemTimeSource()
        guard let start = configuration.clockStart.flatMap({ Calendar.autoupdatingCurrent.date(from: $0) }) else {
            return system
        }
        return ShiftedTimeSource(startingAt: start, base: system)
    }

    /// Builds every module over the opened database.
    @MainActor
    private static func assemble(
        database: AppDatabase, time: any TimeSource, configuration: AppConfiguration, folders: BackupFolders,
        notice: RestoreNotice?
    ) -> AppDependencies {
        let stores = database.stores(time: time)
        let defaults = userDefaults(configuration)
        let shell = RootViewModel(settings: stores.settings, defaults: defaults)
        let days = SystemDayChangeSource()
        let calendar = Calendar.autoupdatingCurrent
        // One timer for the whole app: every screen that starts or stops a session goes through it.
        let timer = TimerService(activeSession: stores.activeSession, time: time)
        let tags = TagsDependencies(
            context: .init(stores: stores, timer: timer, days: days, time: time, calendar: calendar), defaults: defaults
        )
        let menuBar = MenuBarModule(
            dependencies: MenuBarSources(
                stores: stores, timer: timer, time: time, days: days, calendar: calendar, shell: shell),
            usesFakes: configuration.usesInMemoryStore, opensPanelAtLaunch: configuration.opensMenuBarPanel)
        // Before the schedule module, whose idle question can stop a session through it (spec automation D6).
        let commands = AutomationWiring.commands(
            stores: stores, timer: timer, time: time, calendar: calendar, menuBar: menuBar)
        let schedule = ScheduleWiring(
            stores: stores, timer: timer, time: time, days: days, calendar: calendar, stopHandler: commands,
            usesFakes: configuration.usesInMemoryStore
        ).make()
        // While a Settings dialog is open, nothing navigates away and drops it (spec schedule D1).
        shell.addWindowHold { [weak screen = schedule.screen] in screen?.isDialogOpen ?? false }
        let tracker = TrackerWiring(stores: stores, timer: timer, time: time, days: days, calendar: calendar)
            .make(shell: shell)
        if let minutes = configuration.seedSessionMinutes {
            TrackerWiring.seed(minutes: minutes, stores: stores, time: time)
        }
        let timeline = TimelineWiring.make(
            stores: stores, shell: shell, tracker: tracker, days: days, calendar: calendar, defaults: defaults)
        let palette = PaletteWiring.make(stores: stores, shell: shell, tags: tags, tracker: tracker)
        ShellWiring.registerActions(shell: shell, tags: tags)
        let analytics = AnalyticsWiring.make(
            stores: stores, overtime: schedule.overtime, days: days, time: time, calendar: calendar)
        let portability = PortabilityWiring.make(
            database: database, stores: stores, time: time, calendar: calendar, folders: folders, notice: notice)
        let automation = AutomationWiring(
            stores: stores, time: time, days: days, calendar: calendar, schedule: schedule
        ).make(commands: commands)
        return AppDependencies(
            database: database, stores: stores, time: time, shell: shell, timer: timer, tags: tags,
            schedule: schedule, tracker: tracker, timeline: timeline, analytics: analytics,
            menuBar: menuBar, portability: portability, palette: palette, automation: automation)
    }

    /// The window and menu state, shared by `RootView` and `ShellCommands`. `nil` when startup failed, which
    /// disables every Chrono command.
    var shell: RootViewModel? {
        guard case .ready(let dependencies) = self else { return nil }
        return dependencies.shell
    }

    /// For the app's commands: where they leave the `openWindow` action.
    var opener: MainWindowOpener? {
        guard case .ready(let dependencies) = self else { return nil }
        return dependencies.menuBar.opener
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
    let schedule: ScheduleDependencies
    let tracker: TrackerDependencies
    let timeline: TimelineViewModel
    let analytics: AnalyticsViewModel
    let menuBar: MenuBarModule
    let portability: PortabilityDependencies
    let palette: CommandPaletteViewModel
    let automation: AutomationDependencies
}

/// The tags module's view models. One instance each, so their state survives the views being redrawn.
struct TagsDependencies {
    let screen: TagsScreenViewModel
    /// The PROJECTS & TAGS list in the sidebar.
    let sidebar: TagsSidebarViewModel

    /// The screen gets design-system's tag palette here, so its view models need not import `ChronoDesign`
    /// (foundation resolved decision 9).
    @MainActor
    init(context: TagsScreenViewModel.Context, defaults: UserDefaults) {
        screen = TagsScreenViewModel(context: context, presets: TagPalette.presets, defaults: defaults)
        sidebar = TagsSidebarViewModel(
            stores: context.stores, days: context.days, time: context.time, calendar: context.calendar)
    }
}
