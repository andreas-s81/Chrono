import SwiftUI

/// The settings card parts (revision 3), with the schedule screen's sample text.
extension GalleryDemos {
    static var cardHeaders: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                CardHeader(symbol: GallerySymbol.schedule, title: "Workweek", subtitle: "The days you work")
                CardHeader(symbol: GallerySymbol.schedule, title: "Holidays", subtitle: "Public holidays") {
                    Toggle("Holidays", isOn: .constant(true)).labelsHidden()
                }
            }
        }
        .frame(width: GalleryLayout.fieldWidth)
    }

    static var cardDividers: some View {
        CardDivider()
            .frame(width: GalleryLayout.barWidth)
    }

    static var settingRows: some View {
        SettingRow(title: "Lunch break", detail: "Deduct a break from long days") {
            Toggle("Lunch break", isOn: .constant(true)).labelsHidden()
        }
        .frame(width: GalleryLayout.fieldWidth)
    }

    static var choiceTiles: some View {
        HStack(spacing: Spacing.md) {
            ChoiceTile(title: "MON", value: "8h", isSelected: true)
            ChoiceTile(title: "SAT", value: "Off", isSelected: false)
        }
        .frame(width: GalleryLayout.barWidth)
    }
}
