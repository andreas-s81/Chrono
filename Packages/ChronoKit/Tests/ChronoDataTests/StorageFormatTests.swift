import ChronoCore
import GRDB
import Testing

@testable import ChronoData

/// How values land in SQLite. Guards against GRDB defaults silently changing the on-disk format
/// (for example `UUID` as a 16-byte blob when the schema says TEXT).
@Suite("Storage format")
struct StorageFormatTests {
    @Test("Tag ids are stored as uppercase UUID text")
    func tagIdsAreUppercaseText() async throws {
        let database = try AppDatabase.inMemory()
        let tag = Tag(name: "deepwork", colorHex: "#ff6b35", sortOrder: 0)
        try await GRDBTagStore(database: database, time: FixedTimeSource(.testReference)).insert(tag)

        let (type, id) = try await database.writer.read { db -> (String?, String?) in
            let row = try Row.fetchOne(db, sql: "SELECT typeof(id) AS type, id FROM tag")
            return (row?["type"], row?["id"])
        }
        #expect(type == "text")
        #expect(id == tag.id.uuidString)
    }
}
