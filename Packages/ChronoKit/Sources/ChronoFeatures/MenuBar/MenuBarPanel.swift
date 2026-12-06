import ChronoCore
import ChronoDesign
import SwiftUI

extension TimerControlsViewModel {
    /// Closing the panel answers an open question the safe way, forgets a failure it has shown, and saves a typed
    /// title (spec menu-bar D7, D14).
    public func panelClosed() async {
        question = nil
        await flushTitle()
        failure = nil
    }
}

/// The panel under the status item (spec menu-bar D8–D13): status, clock, the timer controls and today's focus.
public struct MenuBarPanel: View {
    private enum Layout {
        static let width: CGFloat = 340
    }

    /// What assistive technology calls the panel's window.
    public static var windowTitle: String { MenuBarStrings.panelTitle }

    private let controls: TimerControlsViewModel
    private let focus: FocusTargetViewModel
    private let shortcut: QuickStartViewModel
    private let shell: RootViewModel
    private let openWindow: () -> Void

    /// `openWindow` closes the panel and brings up the main window; the composition root provides it.
    public init(
        controls: TimerControlsViewModel, focus: FocusTargetViewModel, shortcut: QuickStartViewModel,
        shell: RootViewModel, openWindow: @escaping () -> Void
    ) {
        self.controls = controls
        self.focus = focus
        self.shortcut = shortcut
        self.shell = shell
        self.openWindow = openWindow
    }

    public var body: some View {
        let theme = shell.theme
        let shape = RoundedRectangle(cornerRadius: Radius.xxl, style: .continuous)
        VStack(alignment: .leading, spacing: Spacing.lg) {
            PanelHeader(controls: controls, keycap: shortcut.keycap, openWindow: openWindow) {
                shell.select(.schedule)
                openWindow()
            }
            PanelClock(controls: controls)
            PanelControls(controls: controls)
            PanelFocus(model: focus)
        }
        .padding(Spacing.xl)
        .frame(width: Layout.width)
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(theme.colors.textPrimary)
        .background(theme.colors.surfaceContainer, in: shape)
        .overlay(shape.strokeBorder(theme.colors.borderSubtle, lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Self.windowTitle)
        .chronoTheme(theme)
    }
}

private struct PanelHeader: View {
    @Environment(\.chronoTheme) private var theme
    let controls: TimerControlsViewModel
    let keycap: String?
    let openWindow: () -> Void
    let openSettings: () -> Void

    var body: some View {
        HStack(spacing: Spacing.md) {
            StatusBadge(state: badge)
                .accessibilityIdentifier(MenuBarAccessibilityID.status)
            if controls.state == .idle {
                Text(MenuBarStrings.readyToTrack)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textSecondary)
            }
            if let keycap {
                Keycap(keycap)
            }
            Spacer(minLength: Spacing.md)
            Button(MenuBarStrings.openFullWindow, systemImage: MenuBarSymbol.openWindow, action: openWindow)
                .buttonStyle(.chronoIcon(size: .compact))
                .accessibilityIdentifier(MenuBarAccessibilityID.openWindow)
            Button(MenuBarStrings.openSettings, systemImage: MenuBarSymbol.settings, action: openSettings)
                .buttonStyle(.chronoIcon(size: .compact))
                .accessibilityIdentifier(MenuBarAccessibilityID.settings)
        }
    }

    private var badge: StatusBadge.State {
        switch controls.state {
        case .idle: .idle
        case .running: .recording
        case .paused: .paused
        }
    }
}

private struct PanelClock: View {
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
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.lg)
        .background(theme.colors.surfaceBase, in: RoundedRectangle(cornerRadius: Radius.xl, style: .continuous))
    }

    private var clock: some View {
        let active = controls.activeDuration(at: controls.now)
        return Text(active.formatted(DurationFormat.clock))
            .chronoFont(.popoverClock)
            .foregroundStyle(controls.state == .running ? theme.colors.accentPrimary : theme.colors.textPrimary)
            .accessibilityLabel(ShellStrings.timer)
            // By the minute, so VoiceOver isn't told about every second (NFR QA6).
            .accessibilityValue(active.formatted(DurationFormat.compactMinutes.locale(locale)))
            .accessibilityIdentifier(MenuBarAccessibilityID.clock)
    }
}

/// The field and the buttons, or the question that has to be answered first (D7).
private struct PanelControls: View {
    @Environment(\.chronoTheme) private var theme
    let controls: TimerControlsViewModel
    @FocusState private var isTyping: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            field
            if let question = controls.question {
                PanelQuestion(controls: controls, question: question)
            } else if controls.session == nil {
                startButton
            } else {
                sessionButtons
            }
            if let failure = controls.failure {
                Text(failure)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.statusDanger)
            }
        }
        .background(
            // Idle, the field keeps the focus so you can type at once; otherwise Space is the timer key.
            SpaceKeyMonitor(releasesInitialFocus: controls.session != nil) { run { await controls.toggle() } }
        )
        .onAppear { isTyping = controls.session == nil }
    }

    private var field: some View {
        ChronoTextField(
            TrackerStrings.focusItem, text: Binding(get: { controls.title }, set: { controls.setTitle($0) }),
            prompt: MenuBarStrings.titlePrompt
        )
        .focused($isTyping)
        .onSubmit {
            isTyping = false
            run { await controls.submitTitle() }
        }
        .onChange(of: isTyping) { was, now in
            if was && !now { Task { await controls.flushTitle() } }
        }
        .accessibilityIdentifier(MenuBarAccessibilityID.title)
    }

    private var startButton: some View {
        Button {
            isTyping = false
            run { await controls.start() }
        } label: {
            HStack(spacing: Spacing.md) {
                Label(TrackerStrings.start, systemImage: MenuBarSymbol.start)
                Text(MenuBarStrings.returnKey).accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(ChronoButtonStyle(.primary))
        .accessibilityIdentifier(MenuBarAccessibilityID.start)
    }

    private var sessionButtons: some View {
        let isRunning = controls.state == .running
        return HStack(spacing: Spacing.md) {
            Button {
                run { await controls.toggle() }
            } label: {
                Label(
                    isRunning ? TrackerStrings.pause : TrackerStrings.resume,
                    systemImage: isRunning ? MenuBarSymbol.pause : MenuBarSymbol.start
                )
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(ChronoButtonStyle(.primary))
            .accessibilityIdentifier(MenuBarAccessibilityID.toggle)
            Button {
                run { await controls.requestLog() }
            } label: {
                Label(MenuBarStrings.stop, systemImage: MenuBarSymbol.stop)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(ChronoButtonStyle(.secondary))
            .accessibilityIdentifier(MenuBarAccessibilityID.stop)
            Button(TrackerViewStrings.discardSession, systemImage: MenuBarSymbol.discard) {
                controls.requestDiscard()
            }
            .buttonStyle(.chronoIcon())
            .accessibilityIdentifier(MenuBarAccessibilityID.discard)
        }
    }

    /// A new command replaces the last failure.
    private func run(_ command: @escaping () async -> Void) {
        controls.failure = nil
        Task { await command() }
    }
}

private struct PanelQuestion: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let controls: TimerControlsViewModel
    let question: TimerQuestion

    var body: some View {
        let words = TimerQuestionWords(locale: locale)
        return VStack(alignment: .leading, spacing: Spacing.md) {
            Text(words.title(question))
                .chronoFont(.bodyEmphasis)
                .accessibilityAddTraits(.isHeader)
            Text(words.message(of: question))
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.textSecondary)
            // A row where the words fit, otherwise one under the other, never wrapped inside a button.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Spacing.md) { buttons(words) }
                VStack(spacing: Spacing.md) { buttons(words) }
            }
        }
    }

    private func buttons(_ words: TimerQuestionWords) -> some View {
        ForEach(question.answers, id: \.self) { answer in
            Button {
                Task { await controls.answer(answer, to: question) }
            } label: {
                Text(words.label(of: answer, in: question))
                    .lineLimit(1)
                    .fixedSize()
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(ChronoButtonStyle(variant(of: answer), shape: .rounded))
            // Esc gives the safe answer.
            .keyboardShortcut(answer == .cancel ? .cancelAction : nil)
        }
    }

    private func variant(of answer: TimerQuestion.Answer) -> ChronoButtonStyle.Variant {
        switch answer {
        case .deduct: .primary
        case .discard: .destructive
        case .keepFullTime, .cancel: .secondary
        }
    }
}

/// Today's logged time against today's target, the sidebar footer's figures (D12).
private struct PanelFocus: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let model: FocusTargetViewModel

    var body: some View {
        // A container, not a `Group`: the task must survive the switch between the two branches.
        VStack(spacing: 0) {
            if model.isRunning {
                TimelineView(.everyMinute) { _ in content }
            } else {
                content
            }
        }
        .task { await model.run() }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack {
                Text(MenuBarStrings.todaysFocus)
                    .chronoFont(.label)
                    .foregroundStyle(theme.colors.textSecondary)
                Spacer(minLength: Spacing.md)
                Text(model.value(locale: locale))
                    .chronoFont(.monoCaption)
            }
            ChronoProgressBar(fraction: model.fraction, label: MenuBarStrings.todaysFocus)
        }
        .padding(Spacing.lg)
        .background(theme.colors.surfaceBase, in: RoundedRectangle(cornerRadius: Radius.xl, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(MenuBarAccessibilityID.focus)
    }
}
