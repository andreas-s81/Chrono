import AppKit
import CoreText
import os

/// The 8 bundled font files (Hanken Grotesk and JetBrains Mono, 4 weights each).
public enum ChronoFonts {
    /// The PostScript names of the bundled fonts, which are also their file names.
    public static let postScriptNames: [String] = ChronoTextStyle.Family.allCases.flatMap { family in
        ChronoTextStyle.Weight.allCases.map { "\(family.rawValue)-\($0.rawValue)" }
    }

    /// Registers the bundled fonts for this process. Safe to call more than once: a font that is already
    /// registered counts as a success. A font that fails is logged, and its text styles fall back to the
    /// system font. Nothing is fetched; the files ship in the package bundle.
    ///
    /// - Parameter logger: where failures and the count go. The caller names the subsystem, so `ChronoDesign`
    ///   holds no app identifier of its own.
    /// - Returns: how many of the 8 fonts are usable afterwards.
    @discardableResult
    public static func register(logger: Logger = Logger()) -> Int {
        for name in postScriptNames {
            registerFont(named: name, logger: logger)
        }
        let available = postScriptNames.filter { NSFont(name: $0, size: 12) != nil }.count
        logger.notice("Fonts registered: \(available, privacy: .public)")
        return available
    }

    private static func registerFont(named name: String, logger: Logger) {
        let family = name.prefix { $0 != "-" }
        guard
            let url = Bundle.module.url(forResource: name, withExtension: "ttf", subdirectory: "Fonts/\(family)")
        else {
            logger.warning("Font file missing from the bundle: \(name, privacy: .public)")
            return
        }

        var error: Unmanaged<CFError>?
        guard !CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error) else { return }
        let failure = error?.takeRetainedValue()
        if let failure, CFErrorGetCode(failure) == CTFontManagerError.alreadyRegistered.rawValue { return }
        logger.warning(
            "Font registration failed for \(name, privacy: .public): \(String(describing: failure), privacy: .public)"
        )
    }
}
