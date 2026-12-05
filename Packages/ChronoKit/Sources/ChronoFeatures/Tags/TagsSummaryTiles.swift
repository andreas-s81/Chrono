import ChronoCore
import ChronoDesign
import SwiftUI

/// Weekly Target Cap, This Week and All-Time (spec tags D7).
struct TagsSummaryTiles: View {
    @Environment(\.locale) private var locale
    let tiles: TagsTiles

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.xl) {
            StatTile(
                title: TagsStrings.weeklyTargetCap,
                value: tiles.capText(locale: locale))
            StatTile(
                title: TagsStrings.thisWeek, value: compact(tiles.thisWeek.activeDuration),
                trailing: tiles.weeklyTargetCap > .zero
                    ? TagsStrings.of(tiles.weeklyTargetCap.formatted(DurationFormat.targetHours.locale(locale))) : nil)
            StatTile(
                title: TagsStrings.allTime, value: compact(tiles.allTime.activeDuration),
                trailing: TagsStrings.entries(tiles.allTime.entryCount))
        }
    }

    private func compact(_ duration: Duration) -> String {
        duration.formatted(DurationFormat.compact.locale(locale))
    }
}
