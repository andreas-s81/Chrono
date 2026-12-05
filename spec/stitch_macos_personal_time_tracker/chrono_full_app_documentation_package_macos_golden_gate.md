# Chrono — Comprehensive App Specification & Native macOS Engineering Master Package

**Product Name:** Chrono  
**Platform:** macOS Golden Gate (macOS 16+) and newer  
**Target Category:** Personal Time-Tracking, Focus Analytics, Productivity  
**Architectural Style:** Modern Pure SwiftUI, Swift 6 Language Mode, Strict Concurrency Checking, Local-First  
**Default Visual Theme:** Obsidian Chrono (`#ff6b35` on `#121318`)  
**Secondary Visual Theme:** Tokyo Night Storm (`#7aa2f7` on `#0e1224`)  

---

## Executive Summary & Modern Platform Vision

Chrono is a precision-engineered, native macOS personal time-tracking application designed for modern Apple Silicon hardware and macOS Golden Gate (macOS 16+). Built strictly with modern Swift 6 concurrency and pure SwiftUI APIs, Chrono eliminates legacy AppKit shims and backwards-compatibility polyfills. 

By targeting macOS Golden Gate and newer, Chrono leverages:
- First-class SwiftUI `MenuBarExtra` with native interactive popover scenes (no `NSStatusItem` / `NSPopover` bridging wrappers needed)
- Modern Swift 6 complete actor isolation and `@Observable` macros
- Direct SwiftData schema migrations with zero legacy SQLite glue code
- Native `TimelineView` Quartz synchronization tuned for ProMotion displays
- macOS Golden Gate design language: deep glass materials, subtle vibrant borders, high-density tabular typography

---

## 1. System Architecture & Modern Data Flow (macOS Golden Gate+)

```
┌────────────────────────────────────────────────────────────────────────────────────────┐
│                              macOS Golden Gate System Layer                            │
│  ┌────────────────────────────────────────┐   ┌─────────────────────────────────────┐  │
│  │ SwiftUI MenuBarExtra (.window / .hud)  │   │ SwiftUI WindowGroup                 │  │
│  │ Direct interactive companion view      │   │ NavigationSplitView Workspace Frame │  │
│  └───────────────────┬────────────────────┘   └───────────────────┬─────────────────┘  │
└──────────────────────┼────────────────────────────────────────────┼────────────────────┘
                       │                                            │
                       ▼                                            ▼
┌────────────────────────────────────────────────────────────────────────────────────────┐
│                        SwiftUI Modern Presentation Layer                               │
│  ┌────────────────────────────────────────┐   ┌─────────────────────────────────────┐  │
│  │ Menu Bar Companion Views               │   │ Main Workspace Views                │  │
│  │ • PopoverIdleView (Quick start)        │   │ • ActiveTrackerTodayView            │  │
│  │ • PopoverActiveView (Running counter)  │   │ • WeeklyTimelineGridView            │  │
│  │ • MicroProgressBar & Today Summary     │   │ • AnalyticsInsightsView             │  │
│  └────────────────────────────────────────┘   │ • TagsManagementView                │  │
│                                               │ • ScheduleSettingsView              │  │
│                                               │ • BackupExportView                  │  │
│                                               └─────────────────────────────────────┘  │
└──────────────────────────────────────┬─────────────────────────────────────────────────┘
                                       │
                                       ▼
┌────────────────────────────────────────────────────────────────────────────────────────┐
│                       Swift 6 Concurrency & Domain State Layer                         │
│  • @Observable @MainActor TimerEngine: ContinuousClock / monotonic elapsed timer       │
│  • @Observable WorkspaceStore: Active view selection, filter states, live drafts       │
│  • @Observable SettingsStore: Workweek definitions, target hours, break intervals      │
│  • SwiftUI .keyboardShortcut & focusedSceneValue command palette handlers              │
└──────────────────────────────────────┬─────────────────────────────────────────────────┘
                                       │
                                       ▼
┌────────────────────────────────────────────────────────────────────────────────────────┐
│                       SwiftData & Native Golden Gate Services                          │
│  • SwiftData ModelContainer: Local encrypted SQLite store with WAL mode                │
│  • Modern EventKit / CalendarStore: Native async calendar & holiday ingestion           │
│  • BackupArchiver: Instant point-in-time snapshotting and compression                  │
│  • Modern Transferable / ExportPipeline: Native UniformTypeIdentifiers streaming       │
└────────────────────────────────────────────────────────────────────────────────────────┘
```

---

## 2. Master Screen & UI Inventory

| Screen ID | Canvas Title | Device / Context | Core Functional Responsibilities | Key User Actions |
| :--- | :--- | :--- | :--- | :--- |
| **SCREEN_22** | **Chrono - Active Tracker & Today** | Desktop Main Window | Primary live tracking hub; hero digital clock (`01:42:21`); task name input with tag pills; summary cards (Logged Today: `05:24`, Focus Sessions: `4`, Daily Target: `90%`); segmented chronological timeline (Morning / Afternoon). | Space to Start/Pause; ⌘⏎ to Log; ⌥T to add tags; ⌘N for new draft. |
| **SCREEN_20** | **Chrono - Weekly Timeline** | Desktop Main Window | 7-day multi-column calendar view (Mon–Sun); visual color-coded duration blocks; overlap detection; right-side inspector drawer with timestamp editor and billable toggle. | Drag-to-create; click block to inspect; filter by project/tag; switch between 15m/30m/60m zoom. |
| **SCREEN_18** | **Chrono - Analytics & Insights** | Desktop Main Window | Productivity intelligence dashboard; weekly focus distribution curves; category breakdown donut chart; 12-week GitHub-style consistency activity heatmap. | Date-range selector (7D / 30D / 90D / YTD); export chart visuals; view billable vs non-billable ratios. |
| **SCREEN_16** | **Chrono - Tags & Lightweight Projects**| Desktop Main Window | Project/tag catalog management; color-dot assignments; hourly billable rate mapping; cumulative logged hours per tag; archive/active states. | Create new tag; reorder tags; adjust default billable status; set tag budgets. |
| **SCREEN_14** | **Chrono - Schedule & Workweek Settings**| Desktop Main Window | Workweek configuration (active days Mon–Fri); weekly required hours (e.g. 40.0h); target daily baseline (8.0h); micro-break recommendations (20-20-20 rule); holiday calendar sync. | Toggle working days; sync macOS regional calendars; configure break reminders; set overtime alerts. |
| **SCREEN_12** | **Chrono - Backup & Export Data** | Desktop Main Window | Data sovereignty engine; automated SQLite snapshot retention schedules (Hourly / Daily / Weekly); snapshot verification status; one-click CSV / JSON export engine; snapshot restore. | "Export to CSV"; "Export JSON Schema"; "Create Instant Backup Snapshot"; "Restore from File". |
| **SCREEN_10** | **Chrono - Menu Bar Quick-Timer Popover**| Menu Bar Window (`MenuBarExtra`) | Streamlined HUD when recording; live stopwatch display; large pause/stop buttons; task title label with tag badge; compact daily target progress bar. | ⌥Space global toggle; Space to pause; ⌘. to stop & commit; click to expand main window. |
| **SCREEN_8** | **Chrono - Menu Bar Popover (Idle State)**| Menu Bar Window (`MenuBarExtra`) | Clean zero-cognitive-load HUD when idle; instant start button; quick-select recent task drafts; today's cumulative logged summary (`5h 24m / 8h 00m`). | ⌥Space to summon; click "Start Timer"; select recent project shortcut. |
| **SCREEN_6** | **Chrono - Active Tracker (Tokyo Night)**| Desktop Main Window | Tokyo Night Storm variant showcasing `#0e1224` deep indigo surfaces with `#7aa2f7` storm blue active accents and ice cyan tag badges. | Theme preview and ergonomics audit. |
| **SCREEN_4** | **Chrono - Obsidian vs Tokyo Night** | Desktop Comparison | Side-by-side design benchmark evaluating contrast, dark room eye fatigue, accent hierarchy, and visual ergonomics between Obsidian and Tokyo Night. | Design review; palette selection; documentation comparison. |

---

## 3. Design System & Modern macOS Golden Gate Tokens

### A. Theme Comparison & Token Matrix

| Design Token | Semantic Purpose | Obsidian Chrono (Default) | Tokyo Night Storm (Variant) |
| :--- | :--- | :--- | :--- |
| `surface-base` | Window canvas & background | `#121318` (Neutral Obsidian) | `#0e1224` (Deep Indigo Slate) |
| `surface-low` | Sidebar & secondary panels | `#1a1b20` (Dark Charcoal) | `#161b2d` (Midnight Slate) |
| `surface-container` | Cards, popovers, grouped rows | `#202127` (Container Grey) | `#1f2335` (Storm Grey) |
| `surface-high` | Elevated hovers & toolbars | `#282930` (Elevated Grey) | `#24283b` (Elevated Indigo) |
| `accent-primary` | Live timer, active buttons, focus | `#ff6b35` (Warm Electric Amber) | `#7aa2f7` (Tokyo Storm Blue) |
| `accent-secondary` | Secondary indicators, milestones | `#f9a03f` (Golden Amber) | `#7dcfff` (Ice Cyan) |
| `accent-tertiary` | Alternate category tags | `#4ea8de` (Sky Blue) | `#bb9af7` (Soft Lavender) |
| `text-primary` | High-contrast headings & clock | `#f4f4f6` (Crisp Off-White) | `#c0caf5` (Periwinkle White) |
| `text-secondary` | Body text, table data | `#a2a3b0` (Muted Grey) | `#a9b1d6` (Soft Slate) |
| `text-muted` | Hotkey hints, empty states | `#626370` (Subtle Dim Grey) | `#565f89` (Deep Muted Slate) |
| `border-subtle` | Card borders, dividers | `rgba(255, 255, 255, 0.08)` | `rgba(52, 56, 76, 0.60)` |

### B. Typography Hierarchy
- **Font Family:** `Hanken Grotesk`, `SF Pro Display`, `SF Pro Text`, `SF Mono`
- **Hero Digital Stopwatch:** `4.5rem (72px)`, Monospace Tabular Figures (`font-variant-numeric: tabular-nums;`), SemiBold (`font-weight: 600`).
- **Section Headers:** `1.125rem (18px)`, Font Weight 600, Tracking `-0.015em`.
- **Card Metrics & KPIs:** `1.5rem (24px)`, Font Weight 700.
- **Body & Row Text:** `0.875rem (14px)`, Font Weight 400, Line Height `1.4`.
- **Keycaps & Badges:** `0.6875rem (11px)`, Font Weight 600, Uppercase, Tracking `0.05em`.

---

## 4. Modern Zero-Mouse Keyboard Map

| Shortcut | Scope | Functional Action | Implementation in Golden Gate |
| :--- | :--- | :--- | :--- |
| **`⌥Space`** | Global (System-wide) | Toggle Menu Bar Quick-Timer Popover | Modern SwiftUI MenuBarExtra activation / global shortcut observer |
| **`Space`** | Main Window / Popover | Pause / Resume Active Timer | Pure SwiftUI `.keyboardShortcut(.space, modifiers: [])` |
| **`⌘⏎`** | Main Window / Popover | Stop & Commit Active Entry | Commits session to SwiftData ModelContext |
| **`⌘1`** | Main Window | Navigate to Active Tracker & Today | Direct `@Binding` navigation state selection |
| **`⌘2`** | Main Window | Navigate to Weekly Timeline | Direct `@Binding` navigation state selection |
| **`⌘3`** | Main Window | Navigate to Analytics & Insights | Direct `@Binding` navigation state selection |
| **`⌘N`** | Main Window | Create New Manual Log Entry | Opens native inspector sheet |
| **`⌘K`** | Main Window | Open Global Command Palette & Search | Native `.searchable` / command palette window |
| **`⌘,`** | Main Window | Open Schedule & Preferences | Standard macOS Settings scene |
| **`⌘E`** | Main Window | Open Backup & Export Hub | Navigates to Backup & Export |
| **`⌥T`** | Main Window | Focus Inline Tag Input | Accessible focus binding `@FocusState` |
| **`⌘Q`** | macOS System | Quit Chrono App | Automatic SwiftData auto-save on scene dismissal |

---

## 5. Modern Persistence Schema (SwiftData for macOS Golden Gate+)

Built directly using Swift 6 SwiftData with macro attributes:

```swift
import Foundation
import SwiftData

@Model
public final class TimeEntry {
    @Attribute(.unique) public var id: UUID
    public var title: String
    public var startTime: Date
    public var endTime: Date?
    public var durationSeconds: Double
    public var isBillable: Bool
    public var notes: String?
    
    @Relationship(inverse: \Tag.entries)
    public var tags: [Tag]
    
    public init(
        id: UUID = UUID(),
        title: String,
        startTime: Date = .now,
        endTime: Date? = nil,
        durationSeconds: Double = 0,
        isBillable: Bool = true,
        notes: String? = nil,
        tags: [Tag] = []
    ) {
        self.id = id
        self.title = title
        self.startTime = startTime
        self.endTime = endTime
        self.durationSeconds = durationSeconds
        self.isBillable = isBillable
        self.notes = notes
        self.tags = tags
    }
}

@Model
public final class Tag {
    @Attribute(.unique) public var name: String
    public var colorHex: String
    public var isDefaultBillable: Bool
    public var hourlyRate: Decimal?
    public var entries: [TimeEntry]
    
    public init(
        name: String,
        colorHex: String,
        isDefaultBillable: Bool = true,
        hourlyRate: Decimal? = nil
    ) {
        self.name = name
        self.colorHex = colorHex
        self.isDefaultBillable = isDefaultBillable
        self.hourlyRate = hourlyRate
        self.entries = []
    }
}
```

---

## 6. High-Precision Swift 6 Timer Engine

No legacy AppKit `CADisplayLink` wrappers. The Golden Gate implementation uses pure Swift Concurrency with monotonic `ContinuousClock`:

```swift
import Foundation
import Observation

@Observable
@MainActor
public final class TimerEngine {
    public private(set) var isRunning: Bool = false
    public private(set) var activeTitle: String = ""
    public private(set) var activeTags: [String] = []
    public private(set) var accumulatedSeconds: TimeInterval = 0
    
    private var startEpoch: ContinuousClock.Instant?
    private var tickerTask: Task<Void, Never>?

    public var currentDuration: TimeInterval {
        guard isRunning, let start = startEpoch else { return accumulatedSeconds }
        let elapsed = ContinuousClock.now - start
        let seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) * 1e-18
        return accumulatedSeconds + seconds
    }

    public var formattedDuration: String {
        let total = Int(currentDuration)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }

    public func start(title: String, tags: [String] = []) {
        guard !isRunning else { return }
        self.activeTitle = title
        self.activeTags = tags
        self.startEpoch = .now
        self.isRunning = true
        
        tickerTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
    }

    public func pause() {
        guard isRunning, let start = startEpoch else { return }
        let elapsed = ContinuousClock.now - start
        accumulatedSeconds += Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) * 1e-18
        startEpoch = nil
        isRunning = false
        tickerTask?.cancel()
    }

    public func stopAndCommit() -> (title: String, duration: TimeInterval, tags: [String]) {
        let finalDuration = currentDuration
        let session = (activeTitle, finalDuration, activeTags)
        pause()
        accumulatedSeconds = 0
        activeTitle = ""
        activeTags = []
        return session
    }
}
```

---

## 7. Pure SwiftUI MenuBarExtra (Eliminating Legacy AppKit Bridge)

macOS Golden Gate features first-class `MenuBarExtra` window scenes, rendering legacy `NSStatusItem` / `NSPopover` controllers obsolete:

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
                .modelContainer(for: [TimeEntry.self, Tag.self])
        }
        .windowStyle(.hiddenTitleBar)
        .windowToolbarStyle(.unified(showsTitle: false))

        // Native Menu Bar Companion (No AppKit shims)
        MenuBarExtra {
            MenuBarPopoverContainerView()
                .environment(timerEngine)
                .modelContainer(for: [TimeEntry.self, Tag.self])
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

        // Native Golden Gate Settings
        Settings {
            ScheduleSettingsView()
                .environment(timerEngine)
        }
    }
}
```

---

## 8. Modern Data Export & Backup Specifications

### A. CSV Export Specification (RFC 4180 standard, UTF-8)
```csv
id,title,start_time,end_time,duration_seconds,formatted_duration,is_billable,tags,notes
"3f1a6c12-87ef-4b20-b8e1-5bc3f2187701","Refactoring telemetry ingestion pipeline","2025-10-24T14:18:22Z","2025-10-24T16:00:40Z",6138,"01:42:18",true,"deepwork,engineering","Fixed memory leak in batch emitter"
```

### B. JSON Export Schema
```json
{
  "version": "2.0",
  "exported_at": "2025-10-24T18:00:00Z",
  "client": "Chrono for macOS Golden Gate+",
  "schema": "https://chrono.app/schema/v2.json",
  "summary": {
    "total_seconds": 19440,
    "total_formatted": "05:24:00",
    "billable_ratio": 0.88,
    "entries_count": 5
  },
  "entries": [
    {
      "id": "3f1a6c12-87ef-4b20-b8e1-5bc3f2187701",
      "title": "Refactoring telemetry ingestion pipeline",
      "start_time": "2025-10-24T14:18:22Z",
      "end_time": "2025-10-24T16:00:40Z",
      "duration_seconds": 6138,
      "is_billable": true,
      "tags": ["deepwork", "engineering"],
      "notes": "Fixed memory leak in batch emitter"
    }
  ]
}
```

---

## 9. App Sandbox & macOS Golden Gate Hardened Runtime

Modern entitlements for macOS Golden Gate:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <!-- App Sandbox -->
    <key>com.apple.security.app-sandbox</key>
    <true/>
    
    <!-- User-selected file export/backup access -->
    <key>com.apple.security.files.user-selected.read-write</key>
    <true/>
    
    <!-- Modern calendar integration for local holidays -->
    <key>com.apple.security.personal-information.calendars</key>
    <true/>
</dict>
</plist>
```
