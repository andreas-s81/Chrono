# Plan: analytics

Source spec: `spec/SPEC-analytics.md` (draft, written autonomously).

## Order and why

```
core rules (pure) ─→ view model on fakes ─→ views ─→ export, wiring, rendering, UI flow
  periods, report,      range, follow, split    cards, charts,   CSV/JSON, PDF/PNG layout,
  encoding              finished/session        heatmap          app wiring, flow
```

The rules carry the edges (previous-period cut, days before data, today, peak window, streak) and the 95% gate,
so they come first. The report is split in two on purpose (spec "View model"): a part built from finished entries
that changes only when the store emits, and the session's contribution added when the view reads it inside its
`TimelineView(.everyMinute)`. The finished part stores **aggregates**, not figures (per-day logged, per-30-minute
active steps, category totals, the previous period's whole-day total and its last day's entries): the same-moment
cut, whether today counts, the peak window, shares, streak and consistency all depend on `now`, so they are
computed in the read pass. The previous period comes from `observeTotals`, not entries. Views are thin over the
view model. The UI flow comes last and cannot run while the
screen is locked.

## Where things go

- `ChronoCore/Analytics/`: `AnalyticsLimits`, `AnalyticsRange`, `AnalyticsPeriod`, `AnalyticsReport` (+ `Aggregates`
  and `report(session:at:)`), `ReportEncoding`.
- `ChronoFeatures/Analytics/`: `AnalyticsViewModel`, strings, identifiers, `AnalyticsScreen`, header (range picker,
  export menu), figure cards, `TrendChart`, `AllocationDonut`, `Heatmap`, `ReportLayout` (non-scrolling, for PDF
  and PNG), export documents, previews.
- `ChronoDesign`: the heatmap steps' opacities as tokens, with a contrast test.
- `App/AnalyticsWiring.swift`; the pasteboard write is a closure from `App/`; the flow extends
  `AppUITests/ShellNavigationTests.swift`.

## Risks

| Risk | Handling |
|---|---|
| UI flow can't run (locked) | rules, view model, rendering, encoding and renderer output tested; flow listed as unverified |
| `ImageRenderer` drops scroll views, charts that need layout, or the environment | a dedicated `ReportLayout`; a rendering test checks the PNG and PDF are non-empty, the right size, and not blank |
| YTD loads a lot | entries only for the range or the streak lookback; the previous period from `observeTotals` plus its last day; performance test (90D 150 ms, YTD 250 ms); no new store method |
| Per-read recomputation in views | the report is stored; views read it once per body |
| Files over 400 lines, bodies over 50 | one type per concern from the start |

## Checkpoints

A after T3 (core coverage, the session-equivalence property test, advisor), B after T5 (view-model coverage), C after T9 (all checks,
release build, energy).
