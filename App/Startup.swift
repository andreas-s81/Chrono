import ChronoCore
import ChronoData
import ChronoFeatures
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
            return .ready(AppDependencies(database: database, stores: database.stores(time: time)))
        } catch let PersistenceError.storageUnavailable(path, underlying) {
            return .failed(StartupFailure(path: path, underlying: underlying))
        } catch {
            return .failed(StartupFailure(path: "Application Support/Chrono", underlying: String(describing: error)))
        }
    }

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
}
