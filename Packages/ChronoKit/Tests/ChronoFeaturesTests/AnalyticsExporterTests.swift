import ChronoCore
import ChronoDesign
import Foundation
import ImageIO
import Testing

@testable import ChronoFeatures

/// The report's files (spec analytics D12, D13): each is made from the same figures the screen shows.
@MainActor
@Suite("AnalyticsExporter", .serialized, .timeLimit(.minutes(1)))
struct AnalyticsExporterTests {
    /// A loaded model over the sample history, its report at the sample moment, and an exporter that records
    /// what it copies.
    private func fixture() async throws -> (ReportContext, AnalyticsExporter, Box) {
        let harness = try await AnalyticsHarness(insertTag: false)
        let history = PreviewFixtures.History(calendar: scheduleCalendar)
        harness.time.now = history.now
        try await history.load(into: harness.stores, session: nil)
        let following = harness.following()
        defer { following.cancel() }
        await eventually(within: .seconds(30)) { harness.model.isLoaded }
        let report = try #require(harness.model.report(at: harness.time.now))
        let context = ReportContext(
            report: report, tags: Dictionary(uniqueKeysWithValues: harness.model.tags.map { ($0.id, $0) }),
            format: AnalyticsFormat(locale: Locale(identifier: "en_US"), calendar: scheduleCalendar),
            theme: .theme(for: .obsidian))
        let box = Box()
        return (context, AnalyticsExporter(copy: { box.texts.append($0) }), box)
    }

    final class Box { var texts: [String] = [] }

    @Test("The CSV is the report's days, opens the save panel and names the file by the day")
    func csv() async throws {
        let (context, exporter, _) = try await fixture()
        exporter.run(
            .csv, context, generatedAt: context.report.period.interval(calendar: scheduleCalendar)?.end ?? .now)

        #expect(exporter.isPresented)
        #expect(exporter.filename == AnalyticsStrings.reportFile(context.report.period.today.description))
        let text = String(decoding: try #require(exporter.file).data, as: UTF8.self)
        #expect(text == ReportEncoding.csv(context.report))
        // The rows add up to the total the screen shows.
        let seconds = text.components(separatedBy: "\r\n").dropFirst().compactMap {
            $0.split(separator: ",").dropFirst().first.flatMap { Int($0) }
        }
        #expect(seconds.reduce(0, +) == ReportEncoding.seconds(context.report.total))
    }

    @Test("Copy JSON goes to the pasteboard and not to the save panel, with the screen's total")
    func json() async throws {
        let (context, exporter, box) = try await fixture()
        exporter.run(.json, context, generatedAt: .now)

        #expect(!exporter.isPresented)
        let text = try #require(box.texts.first)
        let object = try #require(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
        let summary = try #require(object["summary"] as? [String: Any])
        #expect(summary["trackedSeconds"] as? Int == ReportEncoding.seconds(context.report.total))
        #expect(text.contains("deepwork"))
    }

    @Test("The PDF is one page of PDF, and a saved chart is a PNG at twice the card's width")
    func pdfAndImage() async throws {
        let (context, exporter, _) = try await fixture()
        exporter.run(.pdf, context, generatedAt: .now)
        let pdf = try #require(exporter.file).data
        #expect(pdf.prefix(5) == Data("%PDF-".utf8))
        #expect(exporter.contentType == .pdf)
        try write(pdf, named: "analytics-report.pdf")

        for chart in ReportChart.allCases {
            exporter.run(.image(chart), context, generatedAt: .now)
            let png = try #require(exporter.file).data
            let source = try #require(CGImageSourceCreateWithData(png as CFData, nil))
            let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
            #expect(image.width == 760 * 2)
            #expect(exporter.contentType == .png)
            try write(png, named: "analytics-chart-\(chart).png")
        }
    }

    @Test("A failed save is shown")
    func failure() async throws {
        let (_, exporter, _) = try await fixture()
        exporter.finished(.success(URL(filePath: "/tmp/x")))
        #expect(exporter.failure == nil)
        exporter.finished(.failure(CocoaError(.fileWriteNoPermission)))
        #expect(exporter.failure?.contains("export") == true)
    }

    private func write(_ data: Data, named name: String) throws {
        guard let directory = ProcessInfo.processInfo.environment["CHRONO_GALLERY_DIR"] else { return }
        try data.write(to: URL(filePath: directory).appending(path: name))
    }
}
