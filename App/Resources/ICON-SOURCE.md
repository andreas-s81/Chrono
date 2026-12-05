# App icon source

- **Artwork:** `spec/stitch_macos_personal_time_tracker/chrono_app_icon/screen.png` (1024 × 1024 render, Obsidian).
  Only the Obsidian icon ships (spec design-system, resolved decision 5).
- **Crop:** the render has a backdrop around the squircle, so pixels x/y 192…834 (642 × 642) were cut out.
- **Grid:** scaled to the macOS icon grid, an 824 × 824 body at offset 100 on a 1024 canvas, clipped to a rounded
  rectangle with radius 185; everything outside is transparent.
- **Sizes:** `AppIcon.appiconset` holds 16, 32, 128, 256 and 512 pt at @1x and @2x. The same artwork at 128 px is
  `Packages/ChronoKit/Sources/ChronoDesign/Resources/Images/app-icon.png`, drawn by `ChronoAppIcon`.
- **Tool:** a one-off CoreGraphics script (crop, clip, `CGContext.draw` with high interpolation), generated on
  2026-12-05. Re-run it only if the artwork changes.
