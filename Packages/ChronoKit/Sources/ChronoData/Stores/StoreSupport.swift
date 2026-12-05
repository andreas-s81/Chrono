import ChronoCore
import Foundation
import GRDB

/// Ids are stored as uppercase UUID text (schema: `id TEXT`). GRDB's default for `UUID` would be a
/// 16-byte blob, so records use `.chronoText` and raw SQL / key lookups use `databaseKey`.
extension DatabaseUUIDEncodingStrategy {
    static let chronoText = DatabaseUUIDEncodingStrategy.uppercaseString
}

extension UUID {
    /// The form ids take in the database. Use for key lookups and SQL arguments, never `UUID` itself.
    var databaseKey: String { uuidString }
}

/// Runs a store operation and translates anything that isn't already a `ChronoCore.PersistenceError`,
/// so no `DatabaseError` ever reaches a caller.
func translatingErrors<T>(
    path: String, _ operation: () async throws -> T
) async throws(ChronoCore.PersistenceError) -> T {
    do {
        return try await operation()
    } catch let error as ChronoCore.PersistenceError {
        throw error
    } catch {
        throw .storageUnavailable(path: path, underlying: String(describing: error))
    }
}

extension ValueObservation where Reducer: ValueReducer, Reducer.Value: Sendable {
    /// Bridges a GRDB observation into an `AsyncThrowingStream` with translated errors.
    /// Cancelling the consuming task, or dropping the stream, stops the observation.
    func stream(in reader: any DatabaseReader) -> AsyncThrowingStream<Reducer.Value, any Error> {
        let path = reader.path
        let values = self.values(in: reader)
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    for try await value in values {
                        continuation.yield(value)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(
                        throwing: ChronoCore.PersistenceError.storageUnavailable(
                            path: path, underlying: String(describing: error)))
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
