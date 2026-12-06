/// A country (ISO 3166-1 alpha-2) and optionally one of its subdivisions (ISO 3166-2), spec schedule D15.
public struct HolidayRegion: Sendable, Hashable, Codable {
    public var countryCode: String
    /// `nil` means the whole country: national holidays only.
    public var subdivisionCode: String?

    public init(countryCode: String, subdivisionCode: String? = nil) {
        self.countryCode = countryCode
        self.subdivisionCode = subdivisionCode
    }

    /// Whether both codes have the expected shape and the subdivision belongs to the country.
    public var isValid: Bool {
        guard Self.isCountryCode(countryCode) else { return false }
        guard let subdivisionCode else { return true }
        return Self.isSubdivisionCode(subdivisionCode) && subdivisionCode.hasPrefix(countryCode + "-")
    }

    /// `[A-Z]{2}` (D16).
    public static func isCountryCode(_ code: String) -> Bool {
        code.utf8.count == countryCodeLength && code.utf8.allSatisfy(isUppercaseLetter)
    }

    /// `[A-Z]{2}-[A-Z0-9]{1,3}` (D16).
    public static func isSubdivisionCode(_ code: String) -> Bool {
        let parts = code.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 2, isCountryCode(String(parts[0])), suffixLength.contains(parts[1].utf8.count) else {
            return false
        }
        return parts[1].utf8.allSatisfy { isUppercaseLetter($0) || isDigit($0) }
    }

    private static let countryCodeLength = 2
    private static let suffixLength = 1...3

    private static func isUppercaseLetter(_ byte: UInt8) -> Bool {
        byte >= UInt8(ascii: "A") && byte <= UInt8(ascii: "Z")
    }

    private static func isDigit(_ byte: UInt8) -> Bool {
        byte >= UInt8(ascii: "0") && byte <= UInt8(ascii: "9")
    }
}

/// The holiday part of the settings.
public struct HolidaySettings: Sendable, Equatable {
    /// `nil` = no holidays.
    public var region: HolidayRegion?
    /// Whether a holiday on a working day sets that day's target to zero (D15).
    public var adjustsQuota: Bool

    public init(region: HolidayRegion?, adjustsQuota: Bool) {
        self.region = region
        self.adjustsQuota = adjustsQuota
    }
}

/// A country the holiday source knows.
public struct HolidayCountry: Sendable, Equatable, Hashable, Identifiable {
    public let code: String
    public let name: String

    public var id: String { code }

    public init(code: String, name: String) {
        self.code = code
        self.name = name
    }
}

/// One public holiday as cached (D18), before filtering by region.
public struct PublicHoliday: Sendable, Equatable, Hashable {
    public var day: DayKey
    public var localName: String
    public var name: String
    /// `nil` = nationwide.
    public var subdivisionCodes: [String]?

    public init(day: DayKey, localName: String, name: String, subdivisionCodes: [String]? = nil) {
        self.day = day
        self.localName = localName
        self.name = name
        self.subdivisionCodes = subdivisionCodes
    }

    /// The longest holiday or country name Chrono accepts (D16).
    public static let maximumNameLength = 200
}
