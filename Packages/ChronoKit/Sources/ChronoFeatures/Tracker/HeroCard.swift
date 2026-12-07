import ChronoCore
import ChronoDesign
import SwiftUI

/// The focus on the tracker's text fields, so Space knows when it is typing.
enum TrackerFocus: Hashable {
    case title
}

/// Status, clock, work item, tags and the timer buttons.
struct HeroCard: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let model: TrackerViewModel

    private var controls: TimerControlsViewModel { model.controls }

    var body: some View {
        ChronoCard(style: .hero) {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                status
                HeroClock(controls: controls)
                HStack(alignment: .bottom, spacing: Spacing.xl) {
                    VStack(alignment: .leading, spacing: Spacing.lg) {
                        WorkItemField(controls: controls)
                        TagChips(model: model)
                    }
                    Spacer(minLength: Spacing.xl)
                    HeroButtons(model: model)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var status: some View {
        HStack(spacing: Spacing.lg) {
            StatusBadge(state: badge)
                .accessibilityIdentifier(TrackerAccessibilityID.status)
            if let session = controls.session {
                startMenu(session)
            }
        }
        .task(id: controls.session) { await controls.refreshOverlap() }
    }

    /// "Started 10:05" as a menu: the nudges, and the editor for an exact time (spec session-start-edit D5).
    private func startMenu(_ session: ActiveSession) -> some View {
        HStack(spacing: Spacing.md) {
            Menu(TrackerViewStrings.sessionStarted(started(session))) {
                ForEach(TrackerLimits.startEarlierMinutes, id: \.self) { minutes in
                    Button(TrackerViewStrings.startEarlier(minutes)) {
                        Task { await controls.moveStart(by: .minutes(-minutes)) }
                    }
                    .disabled(!controls.canMoveStart(by: .minutes(-minutes)))
                }
                ForEach(TrackerLimits.startLaterMinutes, id: \.self) { minutes in
                    Button(TrackerViewStrings.startLater(minutes)) {
                        Task { await controls.moveStart(by: .minutes(minutes)) }
                    }
                    .disabled(!controls.canMoveStart(by: .minutes(minutes)))
                }
                Divider()
                Button(TrackerViewStrings.setExactStart) { model.edit(.session(session)) }
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .chronoFont(.monoCaption)
            .foregroundStyle(theme.colors.textMuted)
            .help(TrackerViewStrings.changeStart)
            .accessibilityLabel(TrackerViewStrings.changeStart)
            .accessibilityValue(TrackerViewStrings.sessionStarted(started(session)))
            .accessibilityIdentifier(TrackerAccessibilityID.startMenu)
            if controls.overlapCount > 0 {
                Text(TrackerViewStrings.overlapWarning(controls.overlapCount))
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.statusWarning)
                    .accessibilityIdentifier(TrackerAccessibilityID.startOverlap)
                if let first = controls.overlapFirst {
                    Text(TrackerViewStrings.overlapFirst(first, locale: locale, calendar: model.calendar))
                        .chronoFont(.caption)
                        .foregroundStyle(theme.colors.statusWarning)
                }
            }
        }
    }

    private var badge: StatusBadge.State {
        switch controls.state {
        case .idle: .idle
        case .running: .recording
        case .paused: .paused
        }
    }

    /// The time, with the date too when the session started on another day.
    private func started(_ session: ActiveSession) -> String {
        let isToday = model.calendar.isDate(session.firstStartedAt, inSameDayAs: model.now)
        var style = Date.FormatStyle(date: isToday ? .omitted : .abbreviated, time: .standard, locale: locale)
        // The injected calendar's zone, as the day test above uses: the two must agree.
        style.timeZone = model.calendar.timeZone
        return session.firstStartedAt.formatted(style)
    }
}

/// `HH:MM:SS`, ticking only while a session runs (NFR AR7).
private struct HeroClock: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let controls: TimerControlsViewModel

    var body: some View {
        // A stack, not a `Group`, so the identity doesn't change between the two branches.
        VStack {
            if let session = controls.session, session.isRunning {
                TimelineView(.periodic(from: session.firstStartedAt, by: 1)) { _ in clock }
            } else {
                clock
            }
        }
    }

    private var clock: some View {
        let active = controls.activeDuration(at: controls.now)
        return HStack(alignment: .firstTextBaseline, spacing: Spacing.md) {
            Text(active.formatted(DurationFormat.clock))
                .chronoFont(.hero)
                .foregroundStyle(controls.state == .running ? theme.colors.accentPrimary : theme.colors.textPrimary)
                .contentTransition(.numericText())
            Text(TrackerViewStrings.hours)
                .chronoFont(.body)
                .foregroundStyle(theme.colors.textMuted)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityLabel(ShellStrings.timer)
        // By the minute, so VoiceOver isn't told about every second (NFR QA6).
        .accessibilityValue(active.formatted(DurationFormat.compactMinutes.locale(locale)))
        .accessibilityIdentifier(TrackerAccessibilityID.clock)
    }
}

/// "What are you working on right now?" (D5).
private struct WorkItemField: View {
    private enum Layout {
        static let width: CGFloat = 520
    }

    @Environment(\.chronoTheme) private var theme
    let controls: TimerControlsViewModel
    @FocusState private var focus: TrackerFocus?

    var body: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: TrackerSymbol.workItem)
                .foregroundStyle(theme.colors.textMuted)
                .accessibilityHidden(true)
            ChronoTextField(
                TrackerStrings.workItem,
                text: Binding(get: { controls.title }, set: { controls.setTitle($0) }),
                prompt: TrackerStrings.workPrompt
            )
            .focused($focus, equals: .title)
            .onSubmit {
                // Leave the field, so Space is the timer key again.
                focus = nil
                Task { await controls.submitTitle() }
            }
            .onExitCommand { focus = nil }
            .accessibilityIdentifier(TrackerAccessibilityID.title)
            if !controls.title.isEmpty {
                Button(TrackerViewStrings.clearTitle, systemImage: TrackerSymbol.clear) {
                    controls.setTitle("")
                    focus = .title
                }
                .buttonStyle(.chronoIcon(size: .compact))
                .accessibilityIdentifier(TrackerAccessibilityID.clearTitle)
            }
        }
        .frame(maxWidth: Layout.width)
        .onChange(of: focus) { old, new in
            if old == .title && new == nil { Task { await controls.flushTitle() } }
        }
    }
}

/// Pause or Resume (Start when idle) and Log Entry; the session's menu holds Edit and Discard (D9).
private struct HeroButtons: View {
    let model: TrackerViewModel

    private var controls: TimerControlsViewModel { model.controls }

    var body: some View {
        HStack(spacing: Spacing.lg) {
            Button {
                Task { await controls.toggle() }
            } label: {
                Label(toggleTitle, systemImage: controls.state == .running ? TrackerSymbol.pause : TrackerSymbol.play)
            }
            .buttonStyle(ChronoButtonStyle(controls.state == .running ? .primary : .secondary))
            .accessibilityIdentifier(TrackerAccessibilityID.toggle)
            Button {
                Task { await controls.requestLog() }
            } label: {
                Label(TrackerStrings.logEntry, systemImage: TrackerSymbol.log)
            }
            .buttonStyle(ChronoButtonStyle(.secondary))
            .disabled(controls.state == .idle)
            .accessibilityIdentifier(TrackerAccessibilityID.log)
            if let session = controls.session {
                Menu(TrackerViewStrings.sessionActions, systemImage: TrackerSymbol.more) {
                    Button(TrackerViewStrings.editSession) { model.edit(.session(session)) }
                    Button(TrackerViewStrings.discardSession, role: .destructive) { controls.requestDiscard() }
                }
                .labelStyle(.iconOnly)
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .accessibilityIdentifier(TrackerAccessibilityID.sessionMenu)
            }
        }
    }

    private var toggleTitle: String {
        switch controls.state {
        case .idle: TrackerStrings.start
        case .running: TrackerStrings.pause
        case .paused: TrackerStrings.resume
        }
    }
}
