import ChronoCore
import ChronoDesign
import Foundation
import Observation
import SwiftUI
import UniformTypeIdentifiers

/// What the Export menu and the "Save as Image" buttons ask for (spec analytics D12, D13).
enum ReportExport {
    case csv, pdf, json
    case image(ReportChart)
}

/// Makes the files of the analytics screen from the report it shows, and holds the one the save panel is writing.
@MainActor
@Observable
final class AnalyticsExporter {
    var isPresented = false
    var failure: String?
    private(set) var file: SavedFile?
    private(set) var contentType = UTType.commaSeparatedText
    private(set) var filename = ""

    private let copy: (String) -> Void

    /// `copy` puts text on the pasteboard; the app supplies it.
    init(copy: @escaping (String) -> Void) {
        self.copy = copy
    }

    /// Makes the file for `export` from the figures in `context`; the save panel opens for all but the JSON, which
    /// goes to the pasteboard.
    func run(_ export: ReportExport, _ context: ReportContext, generatedAt: Date) {
        let day = context.report.period.today.description
        switch export {
        case .csv:
            present(
                Data(ReportEncoding.csv(context.report).utf8), .commaSeparatedText, AnalyticsStrings.reportFile(day))
        case .pdf:
            present(ReportRenderer.pdf(ReportLayout(context: context)), .pdf, AnalyticsStrings.reportFile(day))
        case .json:
            let names = context.tags.mapValues(\.name)
            copy(
                ReportEncoding.json(
                    context.report, overtime: context.overtime, tagNames: names, generatedAt: generatedAt))
        case .image(let chart):
            let name = AnalyticsStrings.imageFile(Self.name(of: chart), day)
            present(ReportRenderer.png(ChartImage(chart: chart, context: context)), .png, name)
        }
    }

    private func present(_ data: Data?, _ type: UTType, _ name: String) {
        guard let data else {
            failure = AnalyticsStrings.exportFailed(AnalyticsStrings.nothingDrawn)
            return
        }
        file = SavedFile(data: data)
        contentType = type
        filename = name
        isPresented = true
    }

    private static func name(of chart: ReportChart) -> String {
        switch chart {
        case .trend: AnalyticsStrings.trendTitle
        case .categories: AnalyticsStrings.categoryTitle
        case .overtime: AnalyticsStrings.overtimeTitle
        case .heatmap: AnalyticsStrings.heatmapTitle
        }
    }

    /// The save panel finished; a failure is shown.
    func finished(_ result: Result<URL, any Error>) {
        if case .failure(let error) = result {
            failure = AnalyticsStrings.exportFailed(error.localizedDescription)
        }
    }
}
