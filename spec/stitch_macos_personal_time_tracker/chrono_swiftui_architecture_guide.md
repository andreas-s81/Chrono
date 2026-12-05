# Chrono — Native macOS SwiftUI Architecture Guide

A practical engineering guide for building the **Chrono** macOS personal time-tracking app using modern SwiftUI, AppKit interoperability, Swift Concurrency, and native macOS design patterns.

---

## 1. System Architecture Overview

Chrono uses a unidirectional data-flow architecture based on **The Composable Architecture (TCA)** or modern **Observation framework (`@Observable`)** with Swift 5.9+ / macOS 14+ (Sonoma) and macOS 15+ (Sequoia).

```
┌────────────────────────────────────────────────────────────────────────┐
│                          macOS System Layer                            │
│  ┌───────────────────────────┐         ┌────────────────────────────┐  │
│  │ NSStatusItem (Menu Bar)   │         │ AppKit Window Manager      │  │
│  │ NSPopover Controller      │         │ NavigationSplitView Window │  │
│  └─────────────┬─────────────┘         └─────────────┬──────────────┘  │
└────────────────┼─────────────────────────────────────┼─────────────────┘
                 │                                     │
                 ▼                                     ▼
┌────────────────────────────────────────────────────────────────────────┐
│                    Presentation Layer (SwiftUI Views)                  │
│  • MenuBarTimerPopoverView (SCREEN_7, SCREEN_9)                        │
│  • ActiveTrackerTodayView (SCREEN_21)                                  │
│  • WeeklyTimelineGridView (SCREEN_19)                                  │
│  • AnalyticsInsightsView (SCREEN_17)                                   │
│  • ProjectsTagsConfigView (SCREEN_15)                                  │
│  • SettingsView [Schedule, Backup] (SCREEN_13, SCREEN_11)              │
└──────────────────────────────────┬─────────────────────────────────────┘
                                   │
                                   ▼
┌────────────────────────────────────────────────────────────────────────┐
│                   State Management & Domain Layer                      │
│  • @Observable TimerEngine (High-precision CADisplayLink / Clock)     │
│  • @Observable WorkspaceStore (Active selection, filters, stats)       │
│  • @Observable SettingsStore (Workweek rules, export jobs, holidays)   │
│  • KeyboardShortcutCoordinator (Global hotkeys via Carbon/NSEvent)     │
└──────────────────────────────────┬─────────────────────────────────────┘
                                   │
                                   ▼
┌────────────────────────────────────────────────────────────────────────┐
│                    Data Persistence & Services                         │
│  • SwiftData / GRDB SQLite (Local-first, encrypted schema)             │
│  • EventKit / HolidayService (Local calendar & holiday ingestion)      │
│  • BackupArchiver (Automated SQLite snapshotting + compression)        │
│  • ExportService (CSV / JSON streaming exporters)                      │
└────────────────────────────────────────────────────────────────────────┘
```

---

## 2. Directory & Module Structure

```text
Chrono/
├── App/
│   ├── ChronoApp.swift               // @main SwiftUI App entry point
│   ├── MenuBarController.swift       // NSStatusItem + NSPopover bridge
│   ├── WindowManager.swift           // Multi-window & key commands
│   └── ShortcutsHandler.swift        // Global ⌥Space & hotkeys
├── Core/
│   ├── DesignSystem/
│   │   ├── ChronoTheme.swift         // Obsidian & Tokyo Night token sets
│   │   ├── ColorTokens.swift         // Dynamic color definitions
│   │   ├── Typography.swift          // Hanken Grotesk / SF Pro font styles
│   │   └── Components/
│   │       ├── ChronoPillButton.swift
│   │       ├── StatusRingView.swift
│   │       ├── TagBadgeView.swift
│   │       └── KeycapView.swift
│   ├── Extensions/
│   │   ├── TimeInterval+Format.swift // "01:42:21", "5h 24m" formatters
│   │   └── View+Keyboard.swift
│   └── Database/
│       ├── DatabaseManager.swift     // SwiftData container or GRDB setup
│       └── Models/
│           ├── TimeEntry.swift
│           ├── Tag.swift
│           ├── WorkSchedule.swift
│           └── BackupRecord.swift
├── Features/
│   ├── ActiveTracker/
│   │   ├── ActiveTrackerView.swift   // SCREEN_21
│   │   ├── ActiveTrackerViewModel.swift
│   │   └── Components/
│   │       ├── DigitalClockDisplay.swift
│   │       ├── DailyProgressRing.swift
│   │       └── TodayTimelineList.swift
│   ├── MenuBar/
│   │   ├── MenuBarView.swift         // SCREEN_7 (Idle), SCREEN_9 (Active)
│   │   └── MenuBarViewModel.swift
│   ├── Timeline/
│   │   ├── WeeklyTimelineView.swift  // SCREEN_19
│   │   ├── DayColumnView.swift
│   │   └── EntryInspectorDrawer.swift
│   ├── Analytics/
│   │   ├── AnalyticsView.swift       // SCREEN_17
│   │   ├── HeatmapGridView.swift
│   │   └── CategoryDonutChart.swift
│   ├── Projects/
│   │   └── TagsManagementView.swift  // SCREEN_15
│   └── Settings/
│       ├── ScheduleSettingsView.swift// SCREEN_13
│       └── BackupExportView.swift    // SCREEN_11
└── Services/
    ├── TimerEngine.swift             // Background-safe precision ticker
    ├── HolidayImporter.swift         // EventKit / ICS calendar parser
    ├── BackupService.swift           // Auto snapshots & retention
    └── ExportService.swift           // CSV/JSON serialization
```

---

## 3. Theme & Token System (Obsidian & Tokyo Night)

Implement strict token-driven styling to allow switching between **Obsidian Chrono** and **Tokyo Night Storm**:

```swift
import SwiftUI

public enum ChronoThemeIdentifier: String, CaseIterable, Identifiable {
    case obsidian = "Obsidian Chrono"
    case tokyoNight = "Tokyo Night Storm"
    
    public var id: String { rawValue }
}

public protocol ChronoThemePalette {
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

// Environment injection
private struct ChronoThemeKey: EnvironmentKey {
    static let defaultValue: ChronoThemePalette = ObsidianTheme()
}

public extension EnvironmentValues {
    var chronoTheme: ChronoThemePalette {
        get { self[ChronoThemeKey.self] }
        set { self[ChronoThemeKey.self] = newValue }
    }
}
```

---

## 4. Menu Bar Companion (NSStatusItem + NSPopover)

The menu bar icon and popover (`SCREEN_7` & `SCREEN_9`) run inside an `NSStatusItem` managed by AppKit, hosting SwiftUI views via `NSHostingController`.

```swift
import AppKit
import SwiftUI

@MainActor
final class MenuBarController: NSObject {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private let timerEngine: TimerEngine

    init(timerEngine: TimerEngine) {
        self.timerEngine = timerEngine
        super.init()
        setupStatusItem()
        setupPopover()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem.button else { return }

        button.image = NSImage(systemSymbolName: "stopwatch.fill", accessibilityDescription: "Chrono")
        button.action = #selector(togglePopover(_:))
        button.target = self

        // Reactive title update
        Task {
            for await _ in timerEngine.$runningDuration.values {
                updateButtonTitle()
            }
        }
    }

    private func setupPopover() {
        popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        
        // Host the combined Idle/Active SwiftUI popover
        let rootView = MenuBarPopoverContainerView()
            .environment(timerEngine)
        
        popover.contentViewController = NSHostingController(rootView: rootView)
        popover.contentSize = NSSize(width: 360, height: 210)
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    private func updateButtonTitle() {
        guard let button = statusItem.button else { return }
        if timerEngine.isRunning {
            button.title = " " + timerEngine.formattedShortDuration // e.g. " 01:42:21"
        } else {
            button.title = ""
        }
    }
}
```

---

## 5. Main Window Architecture (`NavigationSplitView`)

The main workspace uses macOS Sonoma's `NavigationSplitView` with customizable sidebar persistence:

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
                .navigationSplitViewColumnWidth(min: 210, ideal: 240, max: 300)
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

## 6. High-Precision Timer Engine (`@Observable`)

To avoid drift caused by standard `Timer.publish` when the Mac goes to sleep or under thermal throttling, calculate durations from an absolute monotonic epoch (`ContinuousClock` or `DispatchTime`):

```swift
import Foundation
import Observation

@Observable
final class TimerEngine {
    private(set) var isRunning: Bool = false
    private(set) var activeEntry: TimeEntry? = nil
    private(set) var accumulatedSeconds: TimeInterval = 0
    
    private var startTimestamp: Date?
    private var tickerTask: Task<Void, Never>?

    var currentDuration: TimeInterval {
        guard isRunning, let start = startTimestamp else { return accumulatedSeconds }
        return accumulatedSeconds + Date().timeIntervalSince(start)
    }

    var formattedDigitalHMS: (hours: String, minutes: String, seconds: String) {
        let total = Int(currentDuration)
        let h = String(format: "%02d", total / 3600)
        let m = String(format: "%02d", (total % 3600) / 60)
        let s = String(format: "%02d", total % 60)
        return (h, m, s)
    }

    func start(title: String, tags: [String] = []) {
        guard !isRunning else { return }
        startTimestamp = Date()
        isRunning = true
        
        tickerTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                // Triggers observation updates across SwiftUI views
            }
        }
    }

    func pause() {
        guard isRunning, let start = startTimestamp else { return }
        accumulatedSeconds += Date().timeIntervalSince(start)
        startTimestamp = nil
        isRunning = false
        tickerTask?.cancel()
    }

    func stopAndCommit() -> TimeEntry? {
        let total = currentDuration
        pause()
        accumulatedSeconds = 0
        startTimestamp = nil
        // Persist to SwiftData / DatabaseManager
        return nil
    }
}
```

---

## 7. Data Models & SwiftData Schema

```swift
import Foundation
import SwiftData

@Model
final class TimeEntry {
    @Attribute(.unique) var id: UUID
    var title: String
    var startTime: Date
    var endTime: Date?
    var durationSeconds: Double
    var isBillable: Bool
    
    @Relationship(inverse: \Tag.entries)
    var tags: [Tag]
    
    init(
        id: UUID = UUID(),
        title: String,
        startTime: Date = .now,
        durationSeconds: Double = 0,
        isBillable: Bool = true,
        tags: [Tag] = []
    ) {
        self.id = id
        self.title = title
        self.startTime = startTime
        self.durationSeconds = durationSeconds
        self.isBillable = isBillable
        self.tags = tags
    }
}

@Model
final class Tag {
    @Attribute(.unique) var name: String
    var colorHex: String
    var isDefaultBillable: Bool
    var entries: [TimeEntry]
    
    init(name: String, colorHex: String, isDefaultBillable: Bool = true) {
        self.name = name
        self.colorHex = colorHex
        self.isDefaultBillable = isDefaultBillable
        self.entries = []
    }
}
```

---

## 8. Keyboard Shortcuts & Global Command Architecture

Chrono relies on frictionless native keyboard navigation:

| Key Binding | Scope | Action |
| :--- | :--- | :--- |
| **`⌥Space`** (Option+Space) | Global Systemwide | Toggle Quick-Timer Popover / Instant Record |
| **`Space`** | Main Window | Pause / Resume current active timer |
| **`⌘1`, `⌘2`, `⌘3`** | Main Window | Switch between Active Tracker, Timeline, Analytics |
| **`⌘N`** | Main Window | Create new manual log draft |
| **`⌘K`** | Main Window | Open Global Command Palette / Search |
| **`⌘,`** | Main Window | Open Schedule & Workweek Preferences |
| **`⌘E`** | Main Window | Trigger Backup & Export modal |

Implement using `.keyboardShortcut()` on invisible buttons or `NSEvent.addLocalMonitorForEvents`.

---

## 9. Performance & Battery Optimization Principles

1. **Menu Bar Inactivity**: When popover is closed and no timer is running, zero display refresh timers run; wakeups are 0/sec.
2. **SwiftUI TimelineView vs Tick loops**: For rendering the running seconds in the main window, use `TimelineView(.periodic(from: .now, by: 1.0))` to delegate screen update scheduling directly to Quartz Compositor and ProMotion (120Hz).
3. **Local-First SQLite Integrity**: Use SQLite WAL (Write-Ahead Logging) mode with auto-checkpointing to allow atomic background snapshots without locking UI reads.
4. **App Sandbox & Hardened Runtime**: Add `com.apple.security.calendars` for EventKit holiday imports and `com.apple.security.files.user-selected.read-write` for custom export destinations.
