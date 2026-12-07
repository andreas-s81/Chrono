/// Accessibility identifiers of the analytics screen (NFR MN4), for UI tests.
public enum AnalyticsAccessibilityID {
    public static let range = "analytics.range"
    public static let failure = "analytics.failure"
    public static let export = "analytics.export"
    public static let exportCSV = "analytics.export.csv"
    public static let exportPDF = "analytics.export.pdf"
    public static let copyJSON = "analytics.export.json"
    public static let total = "analytics.total"
    public static let average = "analytics.average"
    public static let peak = "analytics.peak"
    public static let consistency = "analytics.consistency"
    public static let trend = "analytics.trend"
    public static let categories = "analytics.categories"
    public static let heatmap = "analytics.heatmap"
    public static let streak = "analytics.streak"
    public static let saveTrend = "analytics.save.trend"
    public static let saveCategories = "analytics.save.categories"
    public static let saveHeatmap = "analytics.save.heatmap"
    public static let overtime = "analytics.overtime"
    public static let overtimeTotal = "analytics.overtime.total"
    public static let overtimeChart = "analytics.overtime.chart"
    public static let overtimeTable = "analytics.overtime.table"
    public static let saveOvertime = "analytics.save.overtime"
}

/// The analytics screen's SF Symbols (NFR MN4).
enum AnalyticsSymbol {
    static let export = "square.and.arrow.up"
    static let saveImage = "photo"
    static let changeUp = "arrow.up.right"
    static let changeDown = "arrow.down.right"
    static let flat = "arrow.right"
    static let total = "timer"
    /// Not `speedometer`: its tick marks read as noise to the contrast audit.
    static let average = "divide.circle"
    static let peak = "sun.max"
    static let consistency = "rosette"
    static let streak = "flame"
    static let reached = "checkmark.circle.fill"
}
