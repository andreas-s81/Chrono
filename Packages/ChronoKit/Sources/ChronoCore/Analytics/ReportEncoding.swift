import Foundation

/// The report as CSV and JSON text (spec analytics D12). Both read the same `AnalyticsReport` the screen shows.
public enum ReportEncoding {
    /// The JSON's `format` marker: it keeps a report apart from `data-portability`'s export.
    public static let format = "chrono-report"
    public static let version = 1
    private static let lineBreak = "\r\n"

    /// RFC 4180: a header row and one row per day, `date,tracked_seconds,target_seconds`, CRLF after every row.
    public static func csv(_ report: AnalyticsReport) -> String {
        let rows = report.days.map { "\($0.day),\(seconds($0.logged)),\(seconds($0.target))" }
        return (["date,tracked_seconds,target_seconds"] + rows).map { $0 + lineBreak }.joined()
    }

    /// Version 1, durations in whole seconds, keys sorted. `tagNames` names the tag categories.
    public static func json(_ report: AnalyticsReport, tagNames: [Tag.ID: String], generatedAt: Date) -> String {
        let document = Document(
            format: format, version: version,
            generatedAt: generatedAt.formatted(.iso8601), period: .init(report.period),
            summary: .init(report), days: report.days.map(Document.Day.init),
            categories: report.categories.map { Document.Category($0, tagNames: tagNames) })
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        // The document holds only strings, numbers and nulls, so encoding it cannot fail.
        return (try? String(decoding: encoder.encode(document), as: UTF8.self)) ?? "{}"
    }

    public static func seconds(_ duration: Duration) -> Int {
        Int((duration / .seconds(1)).rounded())
    }

    static func name(of range: AnalyticsRange) -> String {
        switch range {
        case .sevenDays: "7D"
        case .thirtyDays: "30D"
        case .ninetyDays: "90D"
        case .yearToDate: "YTD"
        }
    }
}

private struct Document: Encodable {
    let format: String
    let version: Int
    let generatedAt: String
    let period: Period
    let summary: Summary
    let days: [Day]
    let categories: [Category]

    struct Period: Encodable {
        let range: String
        let from: String
        let to: String
        let days: Int

        init(_ period: AnalyticsPeriod) {
            range = ReportEncoding.name(of: period.range)
            from = period.days.first.map(String.init(describing:)) ?? ""
            to = period.today.description
            days = period.days.count
        }
    }

    struct Summary: Encodable {
        struct Peak: Encodable {
            let start: String
            let end: String
            let shareOfTracked: Double
        }

        let trackedSeconds: Int
        let changeVersusPrevious: Double?
        let averageSecondsPerDay: Int?
        let goalSecondsPerDay: Int?
        let peakFocus: Peak?
        let consistency: Int?
        let targetDaysMet: Int?
        let targetDays: Int?
        let currentStreakDays: Int
        let streakReachedLimit: Bool

        init(_ report: AnalyticsReport) {
            trackedSeconds = ReportEncoding.seconds(report.total)
            changeVersusPrevious = report.change
            averageSecondsPerDay = report.average.map(ReportEncoding.seconds)
            goalSecondsPerDay = report.goal.map(ReportEncoding.seconds)
            peakFocus = report.peak.map {
                Peak(start: Self.clock($0.startMinute), end: Self.clock($0.endMinute), shareOfTracked: $0.share)
            }
            consistency = report.consistency
            targetDaysMet = report.compliance?.met
            targetDays = report.compliance?.of
            currentStreakDays = report.streak.days
            streakReachedLimit = report.streak.reachedLimit
        }

        private static func clock(_ minute: Int) -> String {
            let hours = minute / AnalyticsLimits.minutesPerHour
            let minutes = minute % AnalyticsLimits.minutesPerHour
            return (hours < 10 ? "0" : "") + "\(hours):" + (minutes < 10 ? "0" : "") + "\(minutes)"
        }
    }

    struct Day: Encodable {
        let date: String
        let trackedSeconds: Int
        let targetSeconds: Int

        init(_ figure: AnalyticsReport.DayFigure) {
            date = figure.day.description
            trackedSeconds = ReportEncoding.seconds(figure.logged)
            targetSeconds = ReportEncoding.seconds(figure.target)
        }
    }

    struct Category: Encodable {
        let kind: String
        let name: String?
        let seconds: Int
        let percent: Int

        init(_ category: AnalyticsReport.Category, tagNames: [Tag.ID: String]) {
            seconds = ReportEncoding.seconds(category.duration)
            percent = category.percent
            switch category.kind {
            case .tag(let id):
                kind = "tag"
                name = tagNames[id]
            case .noTag:
                kind = "noTag"
                name = nil
            case .other:
                kind = "other"
                name = nil
            }
        }
    }
}
