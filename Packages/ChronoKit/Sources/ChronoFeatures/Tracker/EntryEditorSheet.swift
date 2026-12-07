import ChronoCore
import ChronoDesign
import SwiftUI

/// The sheet for a new entry, an entry or the current session (spec tracker D14). Cancel (Esc) drops the changes.
struct EntryEditorSheet: View {
    private enum Layout {
        static let width: CGFloat = 520
    }

    @Environment(\.chronoTheme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Bindable var model: EntryEditorViewModel
    let calendar: Calendar

    private var heading: String {
        switch model.mode {
        case .newEntry: TrackerViewStrings.newEntry
        case .entry: TrackerViewStrings.editEntry
        case .session: TrackerViewStrings.currentSession
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xl) {
            Text(heading)
                .chronoFont(.sectionHeader)
                .accessibilityAddTraits(.isHeader)
            field(TrackerViewStrings.activity, text: $model.title, prompt: TrackerStrings.workPrompt)
                .accessibilityIdentifier(TrackerAccessibilityID.editorTitle)
            EditorTimes(model: model)
            EditorTags(model: model)
            notes
            EditorPauses(model: model)
            summary
            buttons
        }
        .padding(Spacing.xxxl)
        .frame(width: Layout.width)
        .foregroundStyle(theme.colors.textPrimary)
        .background(theme.colors.surfaceContainer)
        .environment(\.calendar, calendar)
        .environment(\.timeZone, calendar.timeZone)
        .task { await model.load() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(heading)
    }

    private var notes: some View {
        field(TrackerViewStrings.notes, text: $model.notes)
            .accessibilityIdentifier(TrackerAccessibilityID.editorNotes)
    }

    /// A text field with its name above it.
    private func field(_ label: String, text: Binding<String>, prompt: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(label)
                .chronoFont(.label)
                .foregroundStyle(theme.colors.textSecondary)
                .accessibilityHidden(true)
            ChronoTextField(label, text: text, prompt: prompt)
        }
    }

    @ViewBuilder private var summary: some View {
        if let active = model.activeDuration {
            Text(TrackerViewStrings.activeTime(active.formatted(DurationFormat.clock.locale(locale))))
                .chronoFont(.monoCaption)
                .foregroundStyle(theme.colors.textSecondary)
        }
        if model.overlapCount > 0 {
            Text(TrackerViewStrings.overlapWarning(model.overlapCount))
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.statusWarning)
                .accessibilityIdentifier(TrackerAccessibilityID.editorOverlap)
            if let first = model.overlapFirst {
                Text(TrackerViewStrings.overlapFirst(first, locale: locale, calendar: calendar))
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.statusWarning)
            }
        }
        if let message = model.saveFailure ?? model.problem {
            Text(message)
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.statusDanger)
        }
    }

    private var buttons: some View {
        HStack {
            if model.canDelete {
                // The confirmation comes from the screen's `onDismiss`: an alert can't show while the sheet closes.
                Button(TrackerViewStrings.deleteEntry) {
                    model.requestDelete()
                    dismiss()
                }
                .buttonStyle(ChronoButtonStyle(.destructive, shape: .rounded))
            }
            Spacer()
            Button(TrackerStrings.cancel) { dismiss() }
                .buttonStyle(ChronoButtonStyle(.secondary, shape: .rounded))
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier(TrackerAccessibilityID.editorCancel)
            Button(model.mode == .newEntry ? TrackerViewStrings.createEntry : TrackerViewStrings.saveEntry) {
                Task { if await model.save() { dismiss() } }
            }
            .buttonStyle(ChronoButtonStyle(.primary, shape: .rounded))
            .keyboardShortcut(.defaultAction)
            .disabled(!model.canSave)
            .accessibilityIdentifier(TrackerAccessibilityID.editorSave)
        }
    }
}

/// One date, then the start and end as times (D14b): the standard macOS fields, the date with its calendar popover.
private struct EditorTimes: View {
    @Environment(\.chronoTheme) private var theme
    @Bindable var model: EntryEditorViewModel

    var body: some View {
        HStack(spacing: Spacing.xl) {
            DatePicker(TrackerViewStrings.date, selection: $model.day, displayedComponents: .date)
                .accessibilityIdentifier(TrackerAccessibilityID.editorDate)
            DatePicker(TrackerViewStrings.startTime, selection: $model.startedAt, displayedComponents: .hourAndMinute)
                .accessibilityIdentifier(TrackerAccessibilityID.editorStart)
            if model.canEditTimes {
                end
            }
        }
        .chronoFont(.caption)
        .environment(\.calendar, model.calendar)
        .environment(\.timeZone, model.calendar.timeZone)
        .task(id: model.startedAt) { await model.refreshOverlap() }
    }

    @ViewBuilder private var end: some View {
        if model.showsEndAsTime {
            HStack(spacing: Spacing.sm) {
                DatePicker(TrackerViewStrings.endTime, selection: $model.endTime, displayedComponents: .hourAndMinute)
                    .accessibilityIdentifier(TrackerAccessibilityID.editorEnd)
                if model.endsNextDay {
                    Text(TrackerViewStrings.nextDay)
                        .foregroundStyle(theme.colors.textSecondary)
                        .help(TrackerViewStrings.endsNextDay)
                        .accessibilityLabel(TrackerViewStrings.endsNextDay)
                }
            }
        } else {
            DatePicker(TrackerViewStrings.endTime, selection: $model.endedAt)
                .accessibilityIdentifier(TrackerAccessibilityID.editorEnd)
        }
    }
}

private struct EditorTags: View {
    @Environment(\.chronoTheme) private var theme
    let model: EntryEditorViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(TrackerViewStrings.tags)
                .chronoFont(.label)
                .foregroundStyle(theme.colors.textSecondary)
            ScrollView(.horizontal) {
                HStack(spacing: Spacing.md) {
                    ForEach(model.offeredTags) { tag in
                        TagToggleChip(tag: tag, isChosen: model.tagIDs.contains(tag.id)) { model.toggleTag(tag.id) }
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }
}

private struct EditorPauses: View {
    private enum Layout {
        static let kindWidth: CGFloat = 56
    }

    @Environment(\.chronoTheme) private var theme
    @Bindable var model: EntryEditorViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack {
                Text(TrackerViewStrings.pauses)
                    .chronoFont(.label)
                    .foregroundStyle(theme.colors.textSecondary)
                Spacer()
                Button(TrackerViewStrings.addPause, systemImage: TrackerSymbol.add) { model.addPause() }
                    .buttonStyle(.plain)
                    .chronoFont(.caption)
                    .accessibilityIdentifier(TrackerAccessibilityID.editorAddPause)
            }
            ForEach($model.pauses) { $pause in
                HStack(spacing: Spacing.md) {
                    Text(pause.kind == .idle ? TrackerViewStrings.idlePause : TrackerViewStrings.manualPause)
                        .chronoFont(.caption)
                        .foregroundStyle(theme.colors.textMuted)
                        .frame(width: Layout.kindWidth, alignment: .leading)
                    DatePicker(
                        TrackerViewStrings.pauseStart, selection: $pause.startedAt,
                        displayedComponents: .hourAndMinute)
                    DatePicker(
                        TrackerViewStrings.pauseEnd, selection: $pause.endedAt, displayedComponents: .hourAndMinute)
                    Spacer()
                    Button(TrackerViewStrings.removePause, systemImage: TrackerSymbol.remove) {
                        model.removePause(pause.id)
                    }
                    .buttonStyle(.chronoIcon(size: .compact))
                }
                .labelsHidden()
            }
        }
    }
}
