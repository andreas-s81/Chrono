import ChronoCore
import Foundation
import Synchronization
import Testing

@testable import ChronoSystem

/// What the stub answers with.
private enum Reply: Sendable {
    case response(status: Int, body: Data)
    case failure(URLError.Code)
    case redirect(to: String)
}

private struct StubState: Sendable {
    var reply = Reply.response(status: 200, body: Data("[]".utf8))
    var requests: [URLRequest] = []
}

/// Serves `StubState.reply` to every request and records the requests. No request leaves the process.
private final class StubProtocol: URLProtocol {
    static let state = Mutex(StubState())

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        let reply = Self.state.withLock { state in
            state.requests.append(request)
            return state.reply
        }
        guard let url = request.url else { return }
        switch reply {
        case .failure(let code):
            client?.urlProtocol(self, didFailWithError: URLError(code))
        case .redirect(let target):
            if let location = URL(string: target), let response = response(url, status: 302) {
                client?.urlProtocol(self, wasRedirectedTo: URLRequest(url: location), redirectResponse: response)
                client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
                client?.urlProtocolDidFinishLoading(self)
            }
        case .response(let status, let body):
            if let response = response(url, status: status) {
                client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
                client?.urlProtocol(self, didLoad: body)
                client?.urlProtocolDidFinishLoading(self)
            }
        }
    }

    private func response(_ url: URL, status: Int) -> HTTPURLResponse? {
        HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: [:])
    }
}

private func fixture(_ name: String) throws -> Data {
    let url = try #require(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures"))
    return try Data(contentsOf: url)
}

/// Serialized: the stub's reply is shared.
@Suite("NagerHolidayClient (spec schedule D16, criteria 9 and 10)", .serialized)
struct NagerHolidayClientTests {
    private let client: NagerHolidayClient

    init() {
        let configuration = NagerHolidayClient.configuration()
        configuration.protocolClasses = [StubProtocol.self]
        client = NagerHolidayClient(configuration: configuration)
        StubProtocol.state.withLock { $0 = StubState() }
    }

    private func reply(_ reply: Reply) {
        StubProtocol.state.withLock { $0.reply = reply }
    }

    private func reply(_ body: String, status: Int = 200) {
        reply(.response(status: status, body: Data(body.utf8)))
    }

    private var requests: [URLRequest] { StubProtocol.state.withLock(\.requests) }

    private func holidaysError() async -> HolidayFetchError? {
        do {
            _ = try await client.holidays(year: 2026, countryCode: "DE")
            return nil
        } catch {
            return error
        }
    }

    private func entry(
        date: String = "2026-01-01", name: String = "New Year", counties: String = "null", global: Bool = true,
        types: String = #"["Public"]"#
    ) -> String {
        """
        {"date":"\(date)","localName":"Neujahr","name":"\(name)","global":\(global),"counties":\(counties),\
        "types":\(types)}
        """
    }

    @Test("The recorded country list decodes")
    func countries() async throws {
        reply(.response(status: 200, body: try fixture("countries")))
        let countries = try await client.countries()

        #expect(countries.count > 100)
        #expect(countries.contains(HolidayCountry(code: "DE", name: "Germany")))
    }

    @Test("The recorded 2026 German holidays decode with their regions")
    func holidays() async throws {
        reply(.response(status: 200, body: try fixture("holidays-DE-2026")))
        let holidays = try await client.holidays(year: 2026, countryCode: "DE")
        let epiphany = try #require(holidays.first { $0.name == "Epiphany" })

        #expect(holidays.count == 19)
        #expect(epiphany.day == DayKey(year: 2026, month: 1, day: 6))
        #expect(epiphany.localName == "Heilige Drei Könige")
        #expect(epiphany.subdivisionCodes == ["DE-BW", "DE-BY", "DE-ST"])
        #expect(holidays.first?.subdivisionCodes == nil)
        let bavaria = HolidayRules.applicable(
            holidays, in: HolidayRegion(countryCode: "DE", subdivisionCode: "DE-BY"))
        let berlin = HolidayRules.applicable(holidays, in: HolidayRegion(countryCode: "DE", subdivisionCode: "DE-BE"))
        let national = HolidayRules.applicable(holidays, in: HolidayRegion(countryCode: "DE"))
        #expect(bavaria.contains(epiphany))
        #expect(!berlin.contains(epiphany))
        #expect(national.allSatisfy { $0.subdivisionCodes == nil })
        #expect(national.count == 9)
    }

    @Test("Requests go to the one host, carrying only the year and country code")
    func requestShape() async throws {
        _ = try await client.countries()
        _ = try await client.holidays(year: 2027, countryCode: "DE")

        #expect(
            requests.compactMap(\.url?.absoluteString) == [
                "https://nagerholidays.com/api/v3/AvailableCountries",
                "https://nagerholidays.com/api/v3/PublicHolidays/2027/DE",
            ])
        for request in requests {
            let headers = request.allHTTPHeaderFields ?? [:]
            #expect(headers["User-Agent"] == "Chrono")
            #expect(headers["Accept-Language"] == "en")
            #expect(headers["Cookie"] == nil)
            #expect(headers["Authorization"] == nil)
            #expect(request.httpMethod == "GET")
            #expect(request.httpBody == nil)
            #expect(request.httpBodyStream == nil)
        }
    }

    @Test("The session keeps no cookies, cache or credentials and gives up after 15 s")
    func configuration() {
        let configuration = NagerHolidayClient.configuration()

        #expect(configuration.httpCookieStorage == nil)
        #expect(configuration.urlCache == nil)
        #expect(configuration.urlCredentialStorage == nil)
        #expect(!configuration.httpShouldSetCookies)
        #expect(configuration.timeoutIntervalForRequest == 15)
        #expect(configuration.timeoutIntervalForResource == 15)
        #expect(configuration.httpAdditionalHeaders == nil)
    }

    @Test("Only public holidays are kept; a holiday listed nowhere applies nowhere")
    func typesAndRegions() async throws {
        reply(
            "[\(entry(types: #"["Bank","School"]"#)),\(entry(name: "Kept", types: #"["Bank","Public"]"#)),"
                + "\(entry(name: "Nowhere", global: false))]")
        let holidays = try await client.holidays(year: 2026, countryCode: "DE")

        #expect(holidays.map(\.name) == ["Kept", "Nowhere"])
        #expect(holidays.last?.subdivisionCodes == [])
    }

    @Test("Anything that breaks the format rejects the whole response")
    func invalidResponses() async {
        let long = String(repeating: "x", count: 201)
        let bad = [
            "not json", "{}", #"[{"date":"2026-01-01"}]"#, "[\(entry(date: "2026-13-01"))]",
            "[\(entry(date: "2025-01-01"))]", "[\(entry(name: long))]", "[\(entry(name: ""))]",
            "[\(entry(counties: #"["Bavaria"]"#, global: false))]",
        ]
        for body in bad {
            reply(body)
            #expect(await holidaysError() == .invalidResponse, "\(body.prefix(60))")
        }
        for body in [
            #"[{"countryCode":"Germany","name":"Germany"}]"#, #"[{"countryCode":"DE","name":""}]"#,
            #"[{"countryCode":"DE","name":"a"},{"countryCode":"DE","name":"b"}]"#, "[1]",
        ] {
            reply(body)
            await #expect(throws: HolidayFetchError.invalidResponse) { try await client.countries() }
        }
    }

    @Test("Status codes: 404 is an unknown country, others are reported")
    func statuses() async {
        reply("{}", status: 404)
        #expect(await holidaysError() == .unknownCountry)
        await #expect(throws: HolidayFetchError.httpStatus(404)) { try await client.countries() }
        reply("{}", status: 503)
        #expect(await holidaysError() == .httpStatus(503))
        await #expect(throws: HolidayFetchError.httpStatus(503)) { try await client.countries() }
    }

    @Test("A redirect is not followed")
    func redirect() async {
        reply(.redirect(to: "http://example.invalid/holidays"))

        #expect(await holidaysError() == .httpStatus(302))
        #expect(requests.compactMap(\.url?.host) == ["nagerholidays.com"])
    }

    @Test("A response over 1 MB is refused")
    func tooLarge() async {
        reply(.response(status: 200, body: Data(repeating: 32, count: NagerAPI.maximumResponseBytes + 1)))

        #expect(await holidaysError() == .tooLarge)
    }

    @Test("Timeouts and lost connections are told apart")
    func transport() async {
        reply(.failure(.timedOut))
        #expect(await holidaysError() == .timedOut)
        reply(.failure(.notConnectedToInternet))
        #expect(await holidaysError() == .offline)
    }

    @Test("A country code that isn't one is never sent")
    func badCountry() async {
        await #expect(throws: HolidayFetchError.unknownCountry) {
            try await client.holidays(year: 2026, countryCode: "../x")
        }
        #expect(requests.isEmpty)
    }
}
