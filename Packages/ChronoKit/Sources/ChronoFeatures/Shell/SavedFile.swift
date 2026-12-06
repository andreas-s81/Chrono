import SwiftUI
import UniformTypeIdentifiers

/// A file the save panel writes: export or snapshot bytes that are already made.
struct PortabilityFile: FileDocument {
    static let markdown = UTType(filenameExtension: "md") ?? .plainText
    static let sqlite = UTType(filenameExtension: "sqlite") ?? .data

    static var readableContentTypes: [UTType] { [.json, .commaSeparatedText, markdown, sqlite, .data] }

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
