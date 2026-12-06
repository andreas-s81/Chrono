import ChronoCore
import Foundation
import GRDB

/// SQLite-backed `HolidayStore`: the country list, the fetched country-years and their holidays.
public struct GRDBHolidayStore: HolidayStore {
    private let writer: any DatabaseWriter

    public init(database: AppDatabase) {
        self.writer = database.writer
    }

    public func countries() async throws -> [HolidayCountry] {
        try await translatingErrors(path: writer.path) {
            try await writer.read { db in try Self.fetchCountries(db) }
        }
        .sortedByName()
    }

    public func replaceCountries(_ countries: [HolidayCountry]) async throws {
        try HolidayStoreRules.validate(countries)
        try await translatingErrors(path: writer.path) {
            try await writer.write { db in
                try db.execute(sql: "DELETE FROM holidayCountry")
                for country in countries {
                    try db.execute(
                        sql: "INSERT INTO holidayCountry (code, name) VALUES (?, ?)",
                        arguments: [country.code, country.name])
                }
            }
        }
    }

    public func holidays(countryCode: String, years: ClosedRange<Int>) async throws -> [PublicHoliday] {
        try await translatingErrors(path: writer.path) {
            try await writer.read { db in
                try Self.fetch(
                    db, where: "countryCode = ? AND year BETWEEN ? AND ?",
                    arguments: [countryCode, years.lowerBound, years.upperBound])
            }
        }
    }

    public func replaceHolidays(_ holidays: [PublicHoliday], countryCode: String, year: Int, fetchedAt: Date)
        async throws
    {
        try HolidayStoreRules.validate(holidays, countryCode: countryCode)
        let rows = try holidays.map { holiday in (holiday, try Self.json(holiday.subdivisionCodes)) }
        try await translatingErrors(path: writer.path) {
            try await writer.write { db in
                // Deleting the year removes its holidays (ON DELETE CASCADE).
                try db.execute(
                    sql: "DELETE FROM holidayYear WHERE countryCode = ? AND year = ?", arguments: [countryCode, year])
                try db.execute(
                    sql: "INSERT INTO holidayYear (countryCode, year, fetchedAt) VALUES (?, ?, ?)",
                    arguments: [countryCode, year, fetchedAt])
                for (holiday, codes) in rows {
                    try db.execute(
                        sql: """
                            INSERT INTO publicHoliday (countryCode, year, day, localName, name, subdivisionCodes)
                            VALUES (?, ?, ?, ?, ?, ?)
                            """,
                        arguments: [countryCode, year, holiday.day.description, holiday.localName, holiday.name, codes])
                }
            }
        }
    }

    public func cachedYears(countryCode: String) async throws -> [Int: Date] {
        try await translatingErrors(path: writer.path) {
            try await writer.read { db in
                let rows = try Row.fetchAll(
                    db, sql: "SELECT year, fetchedAt FROM holidayYear WHERE countryCode = ?", arguments: [countryCode])
                return try rows.reduce(into: [:]) { result, row in
                    result[try row.decode(Int.self, forColumn: "year")] = try row.decode(
                        Date.self, forColumn: "fetchedAt")
                }
            }
        }
    }

    public func observeHolidays(countryCode: String) -> AsyncThrowingStream<[PublicHoliday], any Error> {
        ValueObservation.tracking { db in try Self.fetch(db, where: "countryCode = ?", arguments: [countryCode]) }
            .removeDuplicates()
            .stream(in: writer)
    }

    static func fetchCountries(_ db: Database) throws -> [HolidayCountry] {
        try Row.fetchAll(db, sql: "SELECT code, name FROM holidayCountry").map { row in
            HolidayCountry(
                code: try row.decode(String.self, forColumn: "code"),
                name: try row.decode(String.self, forColumn: "name"))
        }
    }

    /// Every cached holiday, of every country.
    static func fetchAll(_ db: Database) throws -> [PublicHoliday] {
        try fetch(db, where: "1 = 1", arguments: [])
    }

    private static func fetch(_ db: Database, where condition: String, arguments: StatementArguments) throws
        -> [PublicHoliday]
    {
        let rows = try Row.fetchAll(
            db, sql: "SELECT day, localName, name, subdivisionCodes FROM publicHoliday WHERE \(condition)",
            arguments: arguments)
        let holidays = try rows.compactMap { row -> PublicHoliday? in
            guard let day = DayKey(try row.decode(String.self, forColumn: "day")) else { return nil }
            let codes = try row.decode(String?.self, forColumn: "subdivisionCodes").map { json in
                try JSONDecoder().decode([String].self, from: Data(json.utf8))
            }
            return PublicHoliday(
                day: day, localName: try row.decode(String.self, forColumn: "localName"),
                name: try row.decode(String.self, forColumn: "name"), subdivisionCodes: codes)
        }
        return HolidayStoreRules.sorted(holidays)
    }

    private static func json(_ codes: [String]?) throws -> String? {
        try codes.map { String(decoding: try JSONEncoder().encode($0), as: UTF8.self) }
    }
}

extension [HolidayCountry] {
    fileprivate func sortedByName() -> [HolidayCountry] { HolidayStoreRules.sorted(self) }
}
