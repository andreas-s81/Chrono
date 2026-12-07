import ChronoCore
import Foundation

/// The words of the analytics screen (NFR MN5).
enum AnalyticsStrings {
    static func loadFailed(_ reason: String) -> String {
        String(localized: "Couldn't load the analytics: \(reason)", bundle: .module)
    }
    static func exportFailed(_ reason: String) -> String {
        String(localized: "Couldn't export the report: \(reason)", bundle: .module)
    }

    static var nothingDrawn: String { String(localized: "Nothing could be drawn.", bundle: .module) }

    // MARK: Header

    static var range: String { String(localized: "Range", bundle: .module) }
    static func range(_ range: AnalyticsRange) -> String {
        switch range {
        case .sevenDays: String(localized: "7D", bundle: .module)
        case .thirtyDays: String(localized: "30D", bundle: .module)
        case .ninetyDays: String(localized: "90D", bundle: .module)
        case .yearToDate: String(localized: "YTD", bundle: .module)
        }
    }
    static var exportReport: String { String(localized: "Export Report", bundle: .module) }
    static var exportCSV: String { String(localized: "Export as CSV", bundle: .module) }
    static var exportPDF: String { String(localized: "Export as PDF", bundle: .module) }
    static var copyJSON: String { String(localized: "Copy Raw JSON", bundle: .module) }
    static var saveImage: String { String(localized: "Save as Image", bundle: .module) }

    // MARK: Figure cards

    static var totalTracked: String { String(localized: "Total Tracked", bundle: .module) }
    static var versusPrevious: String { String(localized: "vs. previous period", bundle: .module) }
    static var versusLastYear: String { String(localized: "vs. same dates last year", bundle: .module) }
    static var noEarlierData: String { String(localized: "No earlier data", bundle: .module) }
    static var dailyAverage: String { String(localized: "Daily Average", bundle: .module) }
    static var perDay: String { String(localized: "per day", bundle: .module) }
    static func goal(_ amount: String) -> String { String(localized: "Goal \(amount)", bundle: .module) }
    static var peakWork: String { String(localized: "Peak Work Window", bundle: .module) }
    static func shareOfTracked(_ share: String) -> String {
        String(localized: "\(share) of tracked time", bundle: .module)
    }
    static func daypart(_ part: AnalyticsReport.PeakWindow.Daypart) -> String {
        switch part {
        case .morning: String(localized: "Morning window", bundle: .module)
        case .afternoon: String(localized: "Afternoon window", bundle: .module)
        case .evening: String(localized: "Evening window", bundle: .module)
        }
    }
    static var consistency: String { String(localized: "Consistency", bundle: .module) }
    static var outOfHundred: String { String(localized: "/ 100", bundle: .module) }
    static func word(_ word: AnalyticsReport.ConsistencyWord) -> String {
        switch word {
        case .consistent: String(localized: "Consistent", bundle: .module)
        case .building: String(localized: "Building", bundle: .module)
        case .irregular: String(localized: "Irregular", bundle: .module)
        }
    }
    static var daysOnTarget: String { String(localized: "Days on target", bundle: .module) }
    static func compliance(count: Int, number: Int) -> String {
        String(localized: "\(count) of \(number)", bundle: .module)
    }

    // MARK: Trend

    static var trendTitle: String { String(localized: "Daily Work Trend", bundle: .module) }
    static var trendSubtitle: String {
        String(localized: "Tracked time per day against your daily target", bundle: .module)
    }
    static func lastDays(count: Int) -> String { String(localized: "Last \(count) days", bundle: .module) }
    static var yearToDate: String { String(localized: "Year to date", bundle: .module) }
    static var legendTracked: String { String(localized: "Tracked", bundle: .module) }
    static var target: String { String(localized: "Target", bundle: .module) }
    static func legendTarget(_ goal: String) -> String { String(localized: "Target (\(goal))", bundle: .module) }
    /// "Dec 7: 8.0h".
    static func dayTime(_ day: String, _ time: String) -> String {
        String(localized: "\(day): \(time)", bundle: .module)
    }

    // MARK: Overtime

    /// The same word as the Schedule screen's card.
    static var overtimeTitle: String { ScheduleStrings.overtimeTitle }
    static var overtimeSubtitle: String { String(localized: "All time, through yesterday", bundle: .module) }
    static func overtimeSeed(_ hours: String) -> String {
        String(localized: "incl. \(hours) from before Chrono", bundle: .module)
    }
    static var overtimeEmpty: String { String(localized: "No overtime counted yet", bundle: .module) }
    static var overtimeChart: String { String(localized: "Overtime by month", bundle: .module) }
    static var month: String { TimelineStrings.scope(.month) }
    static var logged: String { String(localized: "Logged", bundle: .module) }
    static var beforeChrono: String { String(localized: "From before Chrono", bundle: .module) }
    static var earlier: String { String(localized: "Earlier", bundle: .module) }
    /// "January +2.00, February +9.00", the chart read aloud.
    static func spokenMonths(_ months: [String], locale: Locale) -> String {
        months.formatted(.list(type: .and).locale(locale))
    }

    // MARK: Categories

    static var categoryTitle: String { String(localized: "Category Allocation", bundle: .module) }
    static var categorySubtitle: String { String(localized: "Tracked time by first tag", bundle: .module) }
    static var noTag: String { String(localized: "No tag", bundle: .module) }
    static var other: String { String(localized: "Other", bundle: .module) }
    static var total: String { String(localized: "Total", bundle: .module) }
    static func spokenCategory(_ name: String, time: String, share: String) -> String {
        String(localized: "\(name), \(time), \(share)", bundle: .module)
    }

    // MARK: Heatmap

    static var heatmapTitle: String { String(localized: "Activity", bundle: .module) }
    static func lastWeeks(count: Int) -> String { String(localized: "Last \(count) weeks", bundle: .module) }
    static func streak(count: Int) -> String { String(localized: "\(count)-day streak", bundle: .module) }
    static func streakAtLimit(count: Int) -> String {
        String(localized: "\(count)+ day streak", bundle: .module)
    }
    static var less: String { String(localized: "Less", bundle: .module) }
    static var more: String { String(localized: "More", bundle: .module) }

    // MARK: Empty and files

    static var emptyTitle: String { String(localized: "Nothing tracked in this range", bundle: .module) }
    static func reportFile(_ date: String) -> String { String(localized: "Chrono Report \(date)", bundle: .module) }
    static func imageFile(_ chart: String, _ date: String) -> String {
        String(localized: "Chrono \(chart) \(date)", bundle: .module)
    }
}
