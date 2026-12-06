import SwiftUI
import UniformTypeIdentifiers

/// A file the save panel writes, from bytes that are already made: an export, a snapshot copy, or an analytics
/// report or chart.
struct SavedFile: FileDocument {
    static let markdown = UTType(filenameExtension: "md") ?? .plainText
    static let sqlite = UTType(filenameExtension: "sqlite") ?? .data

    static var readableContentTypes: [UTType] { [.json, .commaSeparatedText, markdown, sqlite, .pdf, .png, .data] }

    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
