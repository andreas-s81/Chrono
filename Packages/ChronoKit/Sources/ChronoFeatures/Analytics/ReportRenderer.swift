import CoreGraphics
import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// Draws a view into a PNG or a PDF page (spec analytics D13).
@MainActor
enum ReportRenderer {
    /// Saved charts are drawn at twice the screen's resolution.
    static let imageScale: CGFloat = 2

    /// A PNG of `view` at `imageScale`; `nil` when nothing could be drawn.
    static func png(_ view: some View) -> Data? {
        let renderer = ImageRenderer(content: view)
        renderer.scale = imageScale
        guard let image = renderer.cgImage else { return nil }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }

    /// A one page PDF of `view` at its own size; `nil` when nothing could be drawn.
    static func pdf(_ view: some View) -> Data? {
        let renderer = ImageRenderer(content: view)
        let data = NSMutableData()
        var drawn = false
        renderer.render { size, draw in
            guard let consumer = CGDataConsumer(data: data as CFMutableData) else { return }
            var box = CGRect(origin: .zero, size: size)
            guard let context = CGContext(consumer: consumer, mediaBox: &box, nil) else { return }
            context.beginPDFPage(nil)
            draw(context)
            context.endPDFPage()
            context.closePDF()
            drawn = true
        }
        return drawn ? data as Data : nil
    }
}
