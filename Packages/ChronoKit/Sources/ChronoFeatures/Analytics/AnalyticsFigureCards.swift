import ChronoCore
import ChronoDesign
import SwiftUI

/// The four figures at the top of the screen (spec analytics D3–D6, D9).
struct AnalyticsFigureCards: View {
    @Environment(\.chronoTheme) private var theme
    let report: AnalyticsReport
    let format: AnalyticsFormat

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: Spacing.xl) {
                total
                average
                peak
                consistency
            }
            VStack(spacing: Spacing.xl) {
                HStack(alignment: .top, spacing: Spacing.xl) {
                    total
                    average
                }
                HStack(alignment: .top, spacing: Spacing.xl) {
                    peak
                    consistency
                }
            }
        }
    }

    private var total: some View {
        let change = report.change
        return FigureCard(
            title: AnalyticsStrings.totalTracked, symbol: AnalyticsSymbol.total, value: format.total(report.total),
            trailing: nil
        ) {
            HStack {
                if let change {
                    Label(
                        format.change(change),
                        systemImage: change >= 0 ? AnalyticsSymbol.changeUp : AnalyticsSymbol.changeDown
                    )
                    .foregroundStyle(change >= 0 ? theme.colors.statusSuccess : theme.colors.textSecondary)
                    Spacer()
                    Text(comparison).foregroundStyle(theme.colors.textMuted)
                } else {
                    Text(AnalyticsStrings.noEarlierData).foregroundStyle(theme.colors.textMuted)
                }
            }
        }
        .accessibilityIdentifier(AnalyticsAccessibilityID.total)
    }

    private var comparison: String {
        report.period.range == .yearToDate ? AnalyticsStrings.versusLastYear : AnalyticsStrings.versusPrevious
    }

    private var average: some View {
        let fraction = report.average.flatMap { average in report.goal.map { average / $0 } } ?? 0
        let goal = report.goal.map { AnalyticsStrings.goal(format.hours($0)) } ?? SharedStrings.noValue
        return FigureCard(
            title: AnalyticsStrings.dailyAverage, symbol: AnalyticsSymbol.average,
            value: report.average.map(format.hours) ?? SharedStrings.noValue,
            trailing: report.average == nil ? nil : AnalyticsStrings.perDay
        ) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                ChronoProgressBar(fraction: fraction, label: AnalyticsStrings.dailyAverage)
                Text(goal).foregroundStyle(theme.colors.textMuted)
            }
        }
        .accessibilityIdentifier(AnalyticsAccessibilityID.average)
    }

    private var peak: some View {
        let value = report.peak.map(format.window) ?? SharedStrings.noValue
        let share = report.peak.map { AnalyticsStrings.shareOfTracked(format.percent($0.share)) }
        let part = report.peak.map { AnalyticsStrings.daypart($0.daypart) }
        return FigureCard(
            title: AnalyticsStrings.peakFocus, symbol: AnalyticsSymbol.peak, value: value, trailing: nil
        ) {
            HStack {
                Text(share ?? "")
                    .foregroundStyle(theme.colors.accentTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(FigureLayout.valueScale)
                Spacer(minLength: Spacing.md)
                Text(part ?? "").foregroundStyle(theme.colors.textMuted).lineLimit(1)
            }
        }
        .accessibilityIdentifier(AnalyticsAccessibilityID.peak)
    }

    private var consistency: some View {
        let value = report.consistency.map { $0.formatted(.number.locale(format.locale)) } ?? SharedStrings.noValue
        let word = report.consistencyWord.map(AnalyticsStrings.word)
        let days = report.compliance.map { AnalyticsStrings.compliance(count: $0.met, number: $0.of) }
        return FigureCard(
            title: AnalyticsStrings.consistency, symbol: AnalyticsSymbol.consistency, value: value,
            trailing: report.consistency == nil ? nil : AnalyticsStrings.outOfHundred
        ) {
            HStack {
                Text(word ?? "").foregroundStyle(wordColor)
                Spacer()
                if let days {
                    Text(AnalyticsStrings.daysOnTarget + " " + days).foregroundStyle(theme.colors.textMuted)
                }
            }
        }
        .accessibilityIdentifier(AnalyticsAccessibilityID.consistency)
    }

    private var wordColor: Color {
        switch report.consistencyWord {
        case .consistent: theme.colors.statusSuccess
        case .building: theme.colors.statusWarning
        case .irregular, nil: theme.colors.textSecondary
        }
    }
}

private enum FigureLayout {
    static let minWidth: CGFloat = 200
    static let valueScale: CGFloat = 0.6
}

/// One figure: a caption with its symbol, the value in large type, and a footer.
private struct FigureCard<Footer: View>: View {
    @Environment(\.chronoTheme) private var theme
    let title: String
    let symbol: String
    let value: String
    let trailing: String?
    @ViewBuilder let footer: Footer

    /// What VoiceOver reads for the caption and the value.
    private var spoken: String {
        [title, [value, trailing].compactMap(\.self).joined(separator: " ")].joined(separator: ", ")
    }

    var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.md) {
                // The caption and the value are one element, beside the decorative symbol and not around it. The
                // footer keeps its own elements (a bar, a note): one element over the whole card would hide those,
                // and the contrast audit would judge the symbol and the bar as text.
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: Spacing.md) {
                        Text(title)
                            .chronoFont(.label)
                            .foregroundStyle(theme.colors.textSecondary)
                        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                            Text(value)
                                .chronoFont(.metric)
                                .lineLimit(1)
                                .minimumScaleFactor(FigureLayout.valueScale)
                            if let trailing {
                                Text(trailing)
                                    .chronoFont(.monoCaption)
                                    .foregroundStyle(theme.colors.textMuted)
                            }
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isStaticText)
                    .accessibilityLabel(spoken)
                    Spacer()
                    Image(systemName: symbol)
                        .foregroundStyle(theme.colors.accentPrimary)
                        .accessibilityHidden(true)
                }
                footer.chronoFont(.caption)
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .frame(minWidth: FigureLayout.minWidth)
    }
}
