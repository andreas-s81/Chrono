/// Fetches holiday data from outside the Mac (spec schedule D15, D16). The system adapter is the one network user
/// in Chrono; `FakeHolidaySource` stands in for it in tests, previews and the in-memory app.
public protocol HolidaySource: Sendable {
    func countries() async throws(HolidayFetchError) -> [HolidayCountry]
    /// The public holidays of one year, nationwide and regional.
    func holidays(year: Int, countryCode: String) async throws(HolidayFetchError) -> [PublicHoliday]
}

public enum HolidayFetchError: Error, Equatable, Sendable {
    case offline
    case timedOut
    case httpStatus(Int)
    case invalidResponse
    case tooLarge
    case unknownCountry
}
