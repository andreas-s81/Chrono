import ChronoCore
import Foundation

/// The API Chrono reads holidays from (spec schedule D15, D16).
enum NagerAPI {
    static let scheme = "https"
    static let host = "nagerholidays.com"
    static let countriesPath = "/api/v3/AvailableCountries"
    static let holidaysPath = "/api/v3/PublicHolidays"
    /// A generic name: the request says nothing about who asks.
    static let userAgent = "Chrono"
    /// Sent as a constant, so the system doesn't add the user's language list.
    static let acceptLanguage = "en"
    static let timeout: TimeInterval = 15
    static let maximumResponseBytes = 1_048_576
    static let publicType = "Public"
    static let successStatus = 200
    static let notFoundStatus = 404
}

/// The only network access in Chrono (the one file CONSTRAINTS.md rule B8 lets use URLSession). It sends nothing
/// but the year and country code in the path, keeps no cookies, cache or credentials, follows no redirect, and rejects anything it can't verify.
public struct NagerHolidayClient: HolidaySource {
    private let session: URLSession

    public init() {
        self.init(configuration: Self.configuration())
    }

    /// `configuration` is injected so tests can serve recorded responses.
    init(configuration: URLSessionConfiguration) {
        session = URLSession(configuration: configuration)
    }

    static func configuration() -> URLSessionConfiguration {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        configuration.urlCredentialStorage = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.timeoutIntervalForRequest = NagerAPI.timeout
        configuration.timeoutIntervalForResource = NagerAPI.timeout
        return configuration
    }

    public func countries() async throws(HolidayFetchError) -> [HolidayCountry] {
        let (status, data) = try await get(NagerAPI.countriesPath)
        guard status == NagerAPI.successStatus else { throw .httpStatus(status) }
        return try NagerResponse.countries(from: data)
    }

    public func holidays(year: Int, countryCode: String) async throws(HolidayFetchError) -> [PublicHoliday] {
        guard HolidayRegion.isCountryCode(countryCode) else { throw .unknownCountry }
        let (status, data) = try await get("\(NagerAPI.holidaysPath)/\(year)/\(countryCode)")
        if status == NagerAPI.notFoundStatus { throw .unknownCountry }
        guard status == NagerAPI.successStatus else { throw .httpStatus(status) }
        return try NagerResponse.holidays(from: data, year: year)
    }

    private func get(_ path: String) async throws(HolidayFetchError) -> (status: Int, data: Data) {
        var components = URLComponents()
        components.scheme = NagerAPI.scheme
        components.host = NagerAPI.host
        components.path = path
        guard let url = components.url else { throw .invalidResponse }
        var request = URLRequest(url: url)
        request.setValue(NagerAPI.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue(NagerAPI.acceptLanguage, forHTTPHeaderField: "Accept-Language")
        do {
            let (bytes, response) = try await session.bytes(for: request, delegate: RedirectRefuser())
            guard let status = (response as? HTTPURLResponse)?.statusCode else {
                throw HolidayFetchError.invalidResponse
            }
            return (status, try await capped(bytes))
        } catch let error as HolidayFetchError {
            throw error
        } catch let error as URLError {
            throw error.code == .timedOut ? .timedOut : .offline
        } catch {
            throw .offline
        }
    }

    /// Reads the body, stopping at the size cap.
    private func capped(_ bytes: URLSession.AsyncBytes) async throws -> Data {
        var data = Data()
        for try await byte in bytes {
            guard data.count < NagerAPI.maximumResponseBytes else {
                bytes.task.cancel()
                throw HolidayFetchError.tooLarge
            }
            data.append(byte)
        }
        return data
    }
}

/// A redirect could leave the one allowed host or drop HTTPS, so none is followed.
private final class RedirectRefuser: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest
    ) async -> URLRequest? {
        nil
    }
}
