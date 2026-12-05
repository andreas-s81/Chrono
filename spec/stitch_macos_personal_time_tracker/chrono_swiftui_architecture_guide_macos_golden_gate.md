# Chrono — Native macOS Golden Gate (macOS 16+) SwiftUI Architecture Guide

A modern engineering guide for building the **Chrono** personal time-tracking app exclusively for **macOS Golden Gate (macOS 16+) and newer**. This architecture utilizes pure SwiftUI, modern Swift 6 strict concurrency, SwiftData, and eliminates legacy AppKit wrappers and backwards-compatibility polyfills.

---

## 1. System Architecture Overview (macOS Golden Gate+)

Chrono uses a unidirectional, state-driven reactive architecture built on Swift 6 `@Observable` and SwiftUI scenes:

```
┌────────────────────────────────────────────────────────────────────────┐
│                      macOS Golden Gate System Layer                    │
│  ┌───────────────────────────┐         ┌────────────────────────────┐  │
│  │ MenuBarExtra (.window HUD)│         │ SwiftUI WindowGroup        │  │
│  │ Pure SwiftUI scene        │         │ NavigationSplitView Window │  │
│  └─────────────┬─────────────┘         └─────────────┬──────────────┘  │
└────────────────┼─────────────────────────────────────┼─────────────────┘
                 │                                     │
                 ▼                                     ▼
┌────────────────────────────────────────────────────────────────────────┐
│                   Presentation Layer (Pure SwiftUI Views)              │
│  • MenuBarTimerPopoverView (SCREEN_11, SCREEN_13)                      │
│  • ActiveTrackerTodayView (SCREEN_25)                                  │
│  • WeeklyTimelineGridView (SCREEN_23)                                  │
│  • AnalyticsInsightsView (SCREEN_21)                                   │
│  • ProjectsTagsConfigView (SCREEN_19)                                  │
│  • SettingsView [Schedule, Backup] (SCREEN_17, SCREEN_15)              │
└──────────────────────────────────┬─────────────────────────────────────┘
                                   │
                                   ▼
┌────────────────────────────────────────────────────────────────────────┐
│                State Management & Swift 6 Concurrency                  │
│  • @Observable @MainActor TimerEngine (ContinuousClock monotonic ticks)│
│  • @Observable WorkspaceStore (Active selection, filters, stats)       │
│  • @Observable SettingsStore (Workweek rules, export jobs, holidays)   │
│  • SwiftUI .keyboardShortcut & MenuCommands architecture               │
└──────────────────────────────────┬─────────────────────────────────────┘
                                   │
                                   ▼
┌────────────────────────────────────────────────────────────────────────┐
│                    Data Persistence & Native Services                  │
│  • SwiftData ModelContainer (Local-first, encrypted schema)            │
│  • EventKit / HolidayService (Direct async calendar ingestion)         │
│  • BackupArchiver (Instant SQLite snapshotting + compression)          │
│  • Modern Transferable / UniformTypeIdentifiers streaming exporters    │
└────────────────────────────────────────────────────────────────────────┘
```

---

## 2. Directory & Module Structure

```text
Chrono/
├── App/
│   ├── ChronoApp.swift               // @main pure SwiftUI App with MenuBarExtra & WindowGroup
│   └── ShortcutsHandler.swift        // Native SwiftUI .keyboardShortcut definitions
├── Core/
│   ├── DesignSystem/
│   │   ├── ChronoTheme.swift         // Obsidian & Tokyo Night token protocols
│   │   ├── ColorTokens.swift         // Golden Gate vibrant dark palette
│   │   ├── Typography.swift          // Tabular figures & SF Pro styles
│   │   └── Components/
│   │       ├── ChronoPillButton.swift
│   │       ├── StatusRingView.swift
│   │       ├── TagBadgeView.swift
│   │       └── KeycapView.swift
│   ├── Extensions/
│   │   ├── TimeInterval+Format.swift // "01:42:21", "5h 24m" formatters
│   │   └── View+Keyboard.swift
│   └── Database/
│       ├── DatabaseManager.swift     // SwiftData ModelContainer setup
│       └── Models/
│           ├── TimeEntry.swift       // @Model SwiftData entity
│           ├── Tag.swift             // @Model SwiftData entity
│           ├── WorkSchedule.swift
│           └── BackupRecord.swift
├── Features/
│   ├── ActiveTracker/
│   │   ├── ActiveTrackerView.swift   // SCREEN_25
│   │   ├── ActiveTrackerViewModel.swift
│   │   └── Components/
│   │       ├── DigitalClockDisplay.swift
│   │       ├── DailyProgressRing.swift
│   │       └── TodayTimelineList.swift
│   ├── MenuBar/
│   │   ├── MenuBarView.swift         // SCREEN_11 (Idle), SCREEN_13 (Active)
│   │   └── MenuBarViewModel.swift
│   ├── Timeline/
│   │   ├── WeeklyTimelineView.swift  // SCREEN_23
│   │   ├── DayColumnView.swift
│   │   └── EntryInspectorDrawer.swift
│   ├── Analytics/
│   │   ├── AnalyticsView.swift       // SCREEN_21
│   │   ├── HeatmapGridView.swift
│   │   └── CategoryDonutChart.swift
│   ├── Projects/
│   │   └── TagsManagementView.swift  // SCREEN_19
│   └── Settings/
│       ├── ScheduleSettingsView.swift// SCREEN_17
│       └── BackupExportView.swift    // SCREEN_15
└── Services/
    ├── TimerEngine.swift             // ContinuousClock monotonic precision ticker
    ├── HolidayImporter.swift         // Modern async EventKit parser
    ├── BackupService.swift           // Auto snapshots & retention
    └── ExportService.swift           // Transferable CSV/JSON serialization
```

---

## 3. Theme & Token System (Obsidian & Tokyo Night)

```swift
import SwiftUI

public enum ChronoThemeIdentifier: String, CaseIterable, Identifiable {
    case obsidian = "Obsidian Chrono"
    case tokyoNight = "Tokyo Night Storm"
    
    public var id: String { rawValue }
}

public protocol ChronoThemePalette: Sendable {
    var surfaceBase: Color { get }
    var surfaceLow: Color { get }
    var surfaceContainer: Color { get }
    var surfaceHigh: Color { get }
    var accentPrimary: Color { get }
    var accentSecondary: Color { get }
    var textPrimary: Color { get }
    var textSecondary: Color { get }
    var textMuted: Color { get }
    var borderSubtle: Color { get }
}

public struct ObsidianTheme: ChronoThemePalette {
    public let surfaceBase = Color(hex: "#121318")
    public let surfaceLow = Color(hex: "#1a1b20")
    public let surfaceContainer = Color(hex: "#202127")
    public let surfaceHigh = Color(hex: "#282930")
    public let accentPrimary = Color(hex: "#ff6b35") // Warm Electric Amber
    public let accentSecondary = Color(hex: "#f9a03f")
    public let textPrimary = Color(hex: "#f4f4f6")
    public let textSecondary = Color(hex: "#a2a3b0")
    public let textMuted = Color(hex: "#626370")
    public let borderSubtle = Color.white.opacity(0.08)
}

public struct TokyoNightTheme: ChronoThemePalette {
    public let surfaceBase = Color(hex: "#0e1224")
    public let surfaceLow = Color(hex: "#161b2d")
    public let surfaceContainer = Color(hex: "#1f2335")
    public let surfaceHigh = Color(hex: "#24283b")
    public let accentPrimary = Color(hex: "#7aa2f7") // Tokyo Storm Blue
    public let accentSecondary = Color(hex: "#7dcfff") // Cyan
    public let textPrimary = Color(hex: "#c0caf5")
    public let textSecondary = Color(hex: "#a9b1d6")
    public let textMuted = Color(hex: "#565f89")
    public let borderSubtle = Color(hex: "#34384c").opacity(0.6)
}

// Environment injection using modern Entry macro
public extension EnvironmentValues {
    @Entry var chronoTheme: ChronoThemePalette = ObsidianTheme()
}
```

---

## 4. Modern App Structure (Pure SwiftUI MenuBarExtra)

No `NSStatusItem`, no `NSPopover`, no legacy AppKit view controllers:

```swift
import SwiftUI
import SwiftData

@main
struct ChronoApp: App {
    @State private var timerEngine = TimerEngine()

    var body: some Scene {
        // Main Workspace Window
        WindowGroup {
            ChronoWorkspaceWindowView()
                .environment(timerEngine)
        }
        .windowStyle(.hiddenTitleBar)
        .windowToolbarStyle(.unified(showsTitle: false))
        .modelContainer(for: [TimeEntry.self, Tag.self])

        // Native Menu Bar Companion Popover
        MenuBarExtra {
            MenuBarPopoverContainerView()
                .environment(timerEngine)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "stopwatch.fill")
                if timerEngine.isRunning {
                    Text(timerEngine.formattedDuration)
                        .monospacedDigit()
                }
            }
        }
        .menuBarExtraStyle(.window)

        // Native Settings Scene
        Settings {
            ScheduleSettingsView()
                .environment(timerEngine)
        }
    }
}
```

---

## 5. Main Window Architecture (`NavigationSplitView`)

```swift
import SwiftUI

struct ChronoWorkspaceWindowView: View {
    @Environment(\.chronoTheme) private var theme
    @State private var selectedSidebarItem: SidebarItem? = .activeTimer

    enum SidebarItem: Hashable, CaseIterable {
        case activeTimer   // ⌘1
        case timeline      // ⌘2
        case analytics     // ⌘3
        case projectsTags
        case scheduleSettings
        case backupExport
    }

    var body: some View {
        NavigationSplitView {
            SidebarView(selection: $selectedSidebarItem)
                .navigationSplitViewColumnWidth(min: 210, ideal: 240, max: 280)
                .background(theme.surfaceLow)
        } detail: {
            Group {
                switch selectedSidebarItem {
                case .activeTimer, .none:
                    ActiveTrackerTodayView()
                case .timeline:
                    WeeklyTimelineView()
                case .analytics:
                    AnalyticsInsightsView()
                case .projectsTags:
                    TagsManagementView()
                case .scheduleSettings:
                    ScheduleSettingsView()
                case .backupExport:
                    BackupExportView()
                }
            }
            .background(theme.surfaceBase)
        }
        .navigationTitle("")
        .toolbarBackground(theme.surfaceBase, for: .windowToolbar)
        .preferredColorScheme(.dark)
    }
}
```

---

## 6. High-Precision Drift-Free Swift 6 Timer Engine

```swift
import Foundation
import Observation

@Observable
@MainActor
final class TimerEngine {
    private(set) var isRunning: Bool = false
    private(set) var activeEntry: TimeEntry? = nil
    private(set) var accumulatedSeconds: TimeInterval = 0
    
    private var startInstant: ContinuousClock.Instant?
    private var tickerTask: Task<Void, Never>?

    var currentDuration: TimeInterval {
        guard isRunning, let start = startInstant else { return accumulatedSeconds }
        let elapsed = ContinuousClock.now - start
        let seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) * 1e-18
        return accumulatedSeconds + seconds
    }

    var formattedDuration: String {
        let total = Int(currentDuration)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }

    func start(title: String, tags: [String] = []) {
        guard !isRunning else { return }
        startInstant = .now
        isRunning = true
        
        tickerTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
    }

    func pause() {
        guard isRunning, let start = startInstant else { return }
        let elapsed = ContinuousClock.now - start
        accumulatedSeconds += Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) * 1e-18
        startInstant = nil
        isRunning = false
        tickerTask?.cancel()
    }

    func stopAndCommit() -> (title: String, duration: TimeInterval, tags: [String]) {
        let finalDuration = currentDuration
        let session = (activeEntry?.title ?? "", finalDuration, activeEntry?.tags.map(\.name) ?? [])
        pause()
        accumulatedSeconds = 0
        activeEntry = nil
        return session
    }
}
```

---

## 7. Performance & Battery Optimization (Golden Gate+)

1. **Native `TimelineView` Quartz Scheduling:** Instead of high-frequency CPU polling tasks, UI digital timers render via `TimelineView(.periodic(from: .now, by: 1.0))` synchronizing directly with Quartz Compositor and 120Hz ProMotion displays.
2. **Pure `MenuBarExtra(.window)` Inactivity:** When the popover is closed and no timer is running, wakeups are 0/sec.
3. **SwiftData Direct WAL Mode:** Native SQLite Write-Ahead Logging avoids thread contention and allows atomic snapshots without UI stalls.
4. **Swift 6 Strict Concurrency:** Guaranteed zero data races and memory isolation across background export workers.
