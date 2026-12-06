# Plan: timeline

Source spec: `spec/SPEC-timeline.md` (draft, written autonomously).

## Order and why

```
core rules (pure) ─→ view model on fakes ─→ views ─→ wiring, rendering, UI flow
  span, layout,         follow, navigate,     canvas first, then
  summaries,            editors, presets,     the side column
  placement             overrides
```

The rules carry the edges (midnight cut, lanes, same-moment comparison, placement) and the 95% gate, so they come
first. Views are thin over the view model. The UI flow comes last and cannot run while the screen is locked.

## Where things go

- `ChronoCore/Timeline/`: `TimelineLimits`, `TimelineSpan`, `TimelineLayout`, `WeekSummary`, `MonthSummary`,
  `EntryPlacement`.
- `ChronoFeatures/Timeline/`: `TimelineViewModel` (+`Actions`), strings, identifiers, `TimelineScreen`,
  `TimelineHeader`, `TimelineCanvas`, `TimelineBlockView`, `MonthGrid`, `TimelineLegend`, side-column cards,
  `InspectorCard`, key monitor, previews.
- `ChronoDesign`: the tinted block style, so its contrast can be tested.
- `ChronoFeatures/Tracker`: prefilled new entry in `EntryEditorViewModel`; the "is an editor open?" check.
- `App/TimelineWiring.swift`; `AppUITests/TimelineFlowTests.swift`.

## Risks

| Risk | Handling |
|---|---|
| UI flow can't run (locked) | rules, view model, rendering, real-event key tests; contrast tested in `ChronoDesign` |
| Drag gesture inside a scroll view | the span maths is pure and tested; the gesture itself is listed as unverified |
| A month of blocks is slow to draw | month view draws figures only; performance test on the data |
| Files over 400 lines, bodies over 50 | one type per concern from the start |

## Checkpoints

A after T4 (core coverage), B after T6 (view-model coverage, advisor), C after T9 (all checks, release build).
