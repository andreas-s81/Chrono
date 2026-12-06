import ChronoCore
import ChronoDesign
import SwiftUI

/// "Statutory Holidays" (spec schedule D15–D19): country and region of the draft, the quota switch, the next
/// observed days and how fresh the data is.
struct HolidaysCard: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    @Bindable var model: ScheduleScreenViewModel

    private var holidays: HolidaysViewModel { model.holidays }
    private var region: HolidayRegion? { model.draft.holidays.region }

    var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                ScheduleCardHeader(
                    symbol: ScheduleSymbol.holidays, title: HolidayStrings.title, subtitle: HolidayStrings.subtitle)
                CountryPicker(model: model)
                if region != nil { regionRows }
                quota
                if region != nil {
                    ScheduleDivider()
                    upcoming
                    status
                }
                Text(HolidayStrings.credit)
                    .chronoFont(.micro)
                    .foregroundStyle(theme.colors.textSecondary)
            }
        }
    }

    private var regionRows: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Picker(HolidayStrings.region, selection: subdivision) {
                Text(HolidayStrings.wholeCountry).tag(String?.none)
                ForEach(regionCodes, id: \.self) { code in
                    Text(HolidayStrings.regionName(code)).tag(String?.some(code))
                }
            }
            .accessibilityIdentifier(ScheduleAccessibilityID.region)
            if let summary = holidays.yearSummary(in: region) {
                Text(summary)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textSecondary)
            }
        }
    }

    /// The codes in the data, and the chosen one even before the data is there.
    private var regionCodes: [String] {
        let chosen = region?.subdivisionCode.map { [$0] } ?? []
        return Set(holidays.subdivisions + chosen).sorted()
    }

    private var subdivision: Binding<String?> {
        Binding(get: { region?.subdivisionCode }, set: { model.selectSubdivision($0) })
    }

    private var quota: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Toggle(HolidayStrings.adjustQuota, isOn: $model.draft.holidays.adjustsQuota)
                .toggleStyle(.switch)
                .controlSize(.small)
                .accessibilityIdentifier(ScheduleAccessibilityID.adjustQuota)
            Text(HolidayStrings.adjustDetail(WorkweekRules.averageDay(of: model.draft), locale: locale))
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.textSecondary)
        }
    }

    private var upcoming: some View {
        let days = holidays.upcoming(for: model.draft)
        return VStack(alignment: .leading, spacing: Spacing.md) {
            HStack {
                Text(HolidayStrings.upcoming)
                    .chronoFont(.bodyEmphasis)
                    .foregroundStyle(theme.colors.textPrimary)
                Spacer(minLength: Spacing.md)
                if let range = yearRange(days) {
                    Text(range)
                        .chronoFont(.monoCaption)
                        .foregroundStyle(theme.colors.textSecondary)
                }
            }
            if days.isEmpty {
                Text(HolidayStrings.noUpcoming)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textSecondary)
            }
            ForEach(days) { observed in
                row(observed)
            }
        }
    }

    private func row(_ observed: ObservedHoliday) -> some View {
        let date = shortDate(observed.holiday.day)
        return HStack(spacing: Spacing.md) {
            ColorDot(colorHex: nil)
            Text(observed.holiday.name)
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.textPrimary)
            Spacer(minLength: Spacing.md)
            Text(observed.removed > .zero ? HolidayStrings.removed(date, observed.removed, locale: locale) : date)
                .chronoFont(.monoCaption)
                .foregroundStyle(theme.colors.textSecondary)
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
        .background(theme.colors.surfaceLow, in: Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
    }

    private func shortDate(_ day: DayKey) -> String {
        guard let date = day.noon(in: model.calendar) else { return day.description }
        var style = Date.FormatStyle(locale: locale).month(.abbreviated).day()
        style.timeZone = model.calendar.timeZone
        return date.formatted(style)
    }

    private func yearRange(_ days: [ObservedHoliday]) -> String? {
        guard let first = days.first?.holiday.day.year, let last = days.last?.holiday.day.year else { return nil }
        return first == last ? String(first) : HolidayStrings.yearRange(String(first), String(last))
    }

    private var status: some View {
        HolidayStatusRow(model: model)
    }
}

/// "Updated 5 Dec 2026 · Refresh", the failure with Retry (D17), or why there is nothing yet.
private struct HolidayStatusRow: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let model: ScheduleScreenViewModel

    private var country: String? { model.draft.holidays.region?.countryCode }
    private var isSaved: Bool { country == model.saved.holidays.region?.countryCode }
    private var updated: String? {
        model.holidays.lastUpdated.map { $0.formatted(Date.FormatStyle(date: .abbreviated, locale: locale)) }
    }

    private var text: String {
        switch model.holidays.status {
        case .fetching: HolidayStrings.updating
        case .failed:
            updated.map { HolidayStrings.updateFailed(lastUpdated: $0) } ?? HolidayStrings.updateFailed
        case .idle:
            updated.map(HolidayStrings.updated)
                ?? (isSaved ? HolidayStrings.notDownloaded : HolidayStrings.saveToDownload)
        }
    }

    var body: some View {
        HStack(spacing: Spacing.md) {
            Text(text)
                .chronoFont(.caption)
                .foregroundStyle(
                    model.holidays.status == .failed ? theme.colors.statusDanger : theme.colors.textSecondary
                )
                // The failure names the last update too: wrap it rather than cut it off.
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(ScheduleAccessibilityID.holidayStatus)
            Spacer(minLength: Spacing.md)
            if isSaved, let country, model.holidays.status != .fetching {
                Button(model.holidays.status == .failed ? HolidayStrings.retry : HolidayStrings.refresh) {
                    Task { await model.holidays.refresh(countryCode: country) }
                }
                .buttonStyle(ChronoButtonStyle(.secondary, shape: .rounded))
            }
        }
    }
}
