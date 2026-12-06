import ChronoCore
import Foundation
import Observation

/// What the status item shows (spec menu-bar D4).
public struct MenuBarLabel: Sendable, Equatable {
    public let symbol: String
    public let title: String
    public let accessibility: String
}

/// Follows the session and keeps the status item's label current. Only a running session makes it wake, once a
/// second (D5, NFR QA2).
@MainActor
public final class StatusLabelViewModel {
    public typealias Sleep = @Sendable (Duration) async throws -> Void

    public private(set) var label: MenuBarLabel
    /// Told every new label; the app passes it to the status item.
    public var onChange: ((MenuBarLabel) -> Void)? {
        didSet { onChange?(label) }
    }

    private let stores: Stores
    private let time: any TimeSource
    private let locale: Locale
    private let sleep: Sleep

    public init(
        stores: Stores, time: any TimeSource, locale: Locale = .autoupdatingCurrent,
        sleep: @escaping Sleep = { try await Task.sleep(for: $0) }
    ) {
        self.stores = stores
        self.time = time
        self.locale = locale
        self.sleep = sleep
        label = Self.idle
    }

    private static var idle: MenuBarLabel {
        MenuBarLabel(
            symbol: MenuBarSymbol.timer, title: MenuBarStrings.ready, accessibility: MenuBarStrings.readyAccessibility)
    }

    /// Runs until cancelled.
    public func run() async {
        var ticking: Task<Void, Never>?
        defer { ticking?.cancel() }
        do {
            for try await session in stores.activeSession.observe() {
                ticking?.cancel()
                show(session)
                guard let session, session.isRunning else { continue }
                ticking = Task { await tick(session) }
            }
        } catch {
            LogCategory.timer.logger.error("Status item: \(String(describing: error), privacy: .public)")
        }
    }

    private func tick(_ session: ActiveSession) async {
        while !Task.isCancelled {
            let active = TimerRules.activeDuration(of: session, at: time.now)
            do {
                try await sleep(StatusClock.untilNextSecond(active: active))
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            show(session)
        }
    }

    private func show(_ session: ActiveSession?) {
        let new = label(for: session)
        guard new != label else { return }
        label = new
        onChange?(new)
    }

    private func label(for session: ActiveSession?) -> MenuBarLabel {
        guard let session else { return Self.idle }
        let active = TimerRules.activeDuration(of: session, at: time.now)
        let spoken = active.formatted(DurationFormat.compact.locale(locale))
        return MenuBarLabel(
            symbol: session.isRunning ? MenuBarSymbol.timer : MenuBarSymbol.paused,
            title: active.formatted(DurationFormat.clock),
            accessibility: session.isRunning
                ? MenuBarStrings.recordingAccessibility(spoken) : MenuBarStrings.pausedAccessibility(spoken))
    }
}
