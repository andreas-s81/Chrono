import ChronoCore
import ChronoDesign
import SwiftUI

/// Backup & Export over a few sample snapshots (NFR AR10), in both themes.
private struct PortabilityPreview: View {
    @State private var model: PortabilityViewModel
    private let theme: ChronoTheme

    init(theme: ChronoTheme, populated: Bool) {
        let calendar = Calendar.autoupdatingCurrent
        let now = PreviewFixtures.SampleDay(calendar: calendar).now
        let memory = InMemoryStores()
        let backups = InMemoryBackupStore(snapshots: populated ? Self.sample(now: now) : [])
        let time = FixedTimeSource(now)
        let scheduler = BackupScheduler(
            store: backups, settings: memory.settings, time: time, calendar: calendar, sleep: { _ in })
        _model = State(
            initialValue: PortabilityViewModel(
                stores: memory.stores, backups: backups, scheduler: scheduler, time: time, calendar: calendar,
                quit: {}))
        self.theme = theme
    }

    var body: some View {
        PortabilityScreen(model: model, reveal: {})
            .chronoTheme(theme)
            .frame(width: WindowLayout.defaultSize.width, height: WindowLayout.defaultSize.height)
    }

    private static func sample(now: Date) -> [Snapshot] {
        let kinds: [(SnapshotKind, Duration)] = [
            (.daily, .hours(1)), (.manual, .hours(15)), (.daily, .hours(48)), (.restore, .hours(72)),
        ]
        return kinds.map { kind, age in
            let date = now.addingTimeInterval(-TimeInterval(age.wholeSeconds))
            return Snapshot(
                name: SnapshotName.make(kind: kind, at: date), date: date, kind: kind, byteCount: 4_200_000)
        }
    }
}

#Preview("History · Obsidian") { PortabilityPreview(theme: .obsidian, populated: true) }
#Preview("History · Tokyo Night") { PortabilityPreview(theme: .tokyoNight, populated: true) }
#Preview("Empty · Obsidian") { PortabilityPreview(theme: .obsidian, populated: false) }
