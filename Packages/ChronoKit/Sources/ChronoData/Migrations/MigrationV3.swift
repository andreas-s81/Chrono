import GRDB

/// Schema v3 (spec/SPEC-tags.md "Schema v3"): a tag's short code, description, type and weekly target.
/// Append-only like every migration: once it has run on real data it is never edited.
///
/// The limits repeat `ShortCode`, `Tag.maximumSummaryLength`, `Tag.maximumKindLength` and `TagTarget`;
/// `MigrationV3Tests` asserts they agree (NFR MN2).
enum MigrationV3 {
    static func migrate(_ db: Database) throws {
        try db.execute(sql: tagFields)
    }

    private static let tagFields = """
        ALTER TABLE tag ADD COLUMN shortCode TEXT
          CHECK (shortCode IS NULL OR (length(shortCode) BETWEEN 2 AND 4
                 AND shortCode GLOB '[A-Z]*' AND shortCode NOT GLOB '*[^A-Z0-9]*'));
        ALTER TABLE tag ADD COLUMN summary TEXT
          CHECK (summary IS NULL OR length(summary) BETWEEN 1 AND 200);
        ALTER TABLE tag ADD COLUMN kind TEXT
          CHECK (kind IS NULL OR length(kind) BETWEEN 1 AND 24);
        ALTER TABLE tag ADD COLUMN weeklyTargetSeconds INTEGER
          CHECK (weeklyTargetSeconds IS NULL OR (weeklyTargetSeconds BETWEEN 1800 AND 360000
                 AND weeklyTargetSeconds % 1800 = 0));
        CREATE UNIQUE INDEX tag_shortCode ON tag(shortCode COLLATE NOCASE) WHERE shortCode IS NOT NULL;
        """
}
