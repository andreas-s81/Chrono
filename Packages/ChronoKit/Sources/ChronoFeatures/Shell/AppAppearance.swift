import ChronoCore
import ChronoDesign

/// One-time appearance setup at launch, so the app target needs no direct dependency on `ChronoDesign`.
public enum AppAppearance {
    /// Registers the bundled fonts for this process; it logs `Fonts registered: N`. Call it once, before the
    /// first window draws.
    ///
    /// - Returns: how many of the 8 bundled fonts are available.
    @discardableResult
    public static func registerFonts() -> Int {
        ChronoFonts.register(logger: LogCategory.design.logger)
    }
}
