import GRDB
import Testing

@Suite("GRDB smoke")
struct DatabaseSmokeTests {
    @Test("An in-memory database opens and answers a query")
    func inMemoryDatabaseAnswersQuery() throws {
        let queue = try DatabaseQueue()
        let value = try queue.read { db in try Int.fetchOne(db, sql: "SELECT 1") }
        #expect(value == 1)
    }
}
