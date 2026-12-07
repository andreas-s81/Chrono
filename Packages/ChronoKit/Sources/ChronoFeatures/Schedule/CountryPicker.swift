import ChronoCore
import ChronoDesign
import SwiftUI

/// The country field: a button opening a searchable list of the cached countries. Opening it with an empty cache
/// downloads the list (D17 a).
struct CountryPicker: View {
    private enum Layout {
        static let width: CGFloat = 280
        static let listHeight: CGFloat = 280
    }

    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let model: ScheduleScreenViewModel
    @State private var isChoosing = false
    @State private var query = ""

    private var holidays: HolidaysViewModel { model.holidays }
    private var chosen: String? { model.settings.holidays.region?.countryCode }

    var body: some View {
        Button {
            isChoosing = true
        } label: {
            HStack(spacing: Spacing.md) {
                Text(chosen.map { holidays.countryName($0, locale: locale) } ?? HolidayStrings.chooseCountry)
                    .chronoFont(.bodyEmphasis)
                Spacer(minLength: Spacing.md)
                Image(systemName: ScheduleSymbol.choose)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(ChronoButtonStyle(.secondary, shape: .rounded))
        .accessibilityLabel(HolidayStrings.country)
        .accessibilityValue(chosen.map { holidays.countryName($0, locale: locale) } ?? HolidayStrings.noCountry)
        .accessibilityIdentifier(ScheduleAccessibilityID.country)
        .popover(isPresented: $isChoosing) { list }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            ChronoSearchField(HolidayStrings.searchCountries, text: $query, prompt: HolidayStrings.searchCountries)
                .accessibilityIdentifier(ScheduleAccessibilityID.countrySearch)
            if holidays.countries.isEmpty {
                Text(holidays.status == .failed ? HolidayStrings.countriesUnavailable : HolidayStrings.loadingCountries)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textSecondary)
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Spacing.xxs) {
                    row(HolidayStrings.noCountry, code: nil)
                    ForEach(holidays.matchingCountries(query)) { country in
                        row(country.name, code: country.code)
                    }
                }
            }
            .frame(height: Layout.listHeight)
        }
        .padding(Spacing.lg)
        .frame(width: Layout.width)
        .task { await holidays.openCountryPicker() }
    }

    private func row(_ name: String, code: String?) -> some View {
        Button {
            Task { await model.chooseCountry(code) }
            isChoosing = false
            query = ""
        } label: {
            HStack {
                Text(name).chronoFont(.body)
                Spacer(minLength: Spacing.md)
                if code == chosen {
                    Image(systemName: ScheduleSymbol.selected)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, Spacing.xs)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(code == chosen ? .isSelected : [])
        .accessibilityIdentifier(code.map(ScheduleAccessibilityID.countryRow) ?? ScheduleAccessibilityID.countryRow(""))
    }
}
