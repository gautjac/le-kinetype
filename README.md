# Le Kinétype

A native macOS kinetic-typography tool built to feed **Final Cut Pro**. Design
staggered, real-eased text animation on a timeline and export it in forms FCP can
actually use.

Native SwiftUI (AppKit-backed, **not** Catalyst). macOS 14+. FR-first, bilingual.

## What it does

- **Editor** — live canvas, system font picker, size, color, tracking, line
  spacing, alignment. A scrubbable timeline with play/pause and a duration/hold.
- **Animation rig** — per-character / per-word / per-line staggered animation.
  Presets: fade, rise, slide, scale-pop, spring/overshoot, elastic, typewriter,
  blur-in, rotate-in, **mask-reveal** (glyphs rise from behind a clipped line
  box) and **counter-roll** (per-digit odometer for years/ages/stats). Each
  exposes real parameters. Edit the text or size and the rig **re-times and
  re-flows** automatically across the new element count.
- **Entrance → hold → exit** — an optional staggered exit phase (its own kind,
  easing and timing) so a title animates on *and off*.
- **Custom easing** — a `.custom` cubic-bezier curve with a **draggable curve
  editor** (overshoot supported), alongside the built-in cubic/spring/elastic/
  back curves.
- **Legibility** — per-glyph **drop shadow** and **outline stroke** for supering
  over busy footage.
- **Lower-third kit** — an optional secondary "role" line under the "name" line
  (independent style), anchored lower-left/center, with a rounded **background
  bar**. The role cascades in after the name and honors the same exit.
- **Canvas aids** (preview-only, never exported) — drop a **reference still**
  from the footage to design over the actual shot, plus a broadcast
  **title-safe / action-safe** overlay.
- **Projects** — a project holds **many named titles** (add / duplicate /
  rename / delete / select, edits isolated per title), **undo/redo** (⌘Z/⇧⌘Z),
  and **save/open** a versioned, durable `.kinetype` file (⌘S/⌘O).
- **Live playback** driven by the same renderer the exporters use — what you see
  is what exports.
- **Preset library** — save/load your own presets (Codable JSON in Application
  Support).

## Exports

| Path | What it is | Fidelity |
|------|------------|----------|
| **ProRes 4444 `.mov` (alpha)** | Frame-by-frame AVFoundation render, transparent background. | **Exact.** Every glyph baked. Guaranteed path — drop it over footage. |
| **FCPXML — per glyph** | One native, editable Basic Title **per rig element**, connected on stacked lanes, each with its own Position/Scale/Rotation/Opacity keyframes. DTD-valid (v1.11). | **Exact + editable** for transform presets (fade/rise/slide/scale/spring/elastic/typewriter/rotate). blur/mask/counter aren't a transform on a static title → use ProRes. |
| **FCPXML title (aggregate)** | Valid `.fcpxml` v1.11 with a single native, editable Basic Title. Position / Scale / Rotation / Opacity are keyframed. | Aggregate whole-block motion (one simple editable title). |
| **Motion template `.moti`** | Installs a Titles template under `~/Movies/Motion Templates.localized/Titles/Le Kinétype/`. | Shows in FCP's Titles browser with an editable text parameter. **Per-glyph kinetic animation is NOT reproduced** — the `.moti` format is undocumented; the template is derived from Apple's shipping "Text" title. |
| **PNG sequence (alpha)** | Numbered transparent PNG frames. | Exact, for image-sequence pipelines. |

The app is honest about this in its UI: for exact animation, use ProRes 4444 or
FCPXML. A project with more than one title also offers **batch export** — one
ProRes 4444 (alpha) or one FCPXML per title into a folder, with numbered,
filesystem-safe names.

## Build & run

```sh
./gen.sh                    # XcodeGen → LeKinetype.xcodeproj
./run-mac.sh                # build (Debug) + launch
```

Or directly:

```sh
xcodebuild -project LeKinetype.xcodeproj -scheme LeKinetype \
  -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath /tmp/le-kinetype-dd build
```

Tests:

```sh
xcodebuild -project LeKinetype.xcodeproj -scheme LeKinetype \
  -destination 'platform=macOS' -derivedDataPath /tmp/le-kinetype-dd test
```

Headless sample render (proves the pipeline):

```sh
/tmp/le-kinetype-dd/Build/Products/Debug/LeKinetype.app/Contents/MacOS/LeKinetype \
  -renderSample /tmp/sample.mov -fcpxml /tmp/sample.fcpxml
```

## Architecture

- `Sources/Animation/` — `Easing` (pure eased-curve math + cubic-bezier
  solver), `AnimationPreset` (entrance + exit + kinds), `Rig` (CoreText layout,
  element split/reflow, primary + secondary runs), `Animator` (per-element state
  over the entrance → hold → exit envelope), `FrameRenderer` (the single
  CoreGraphics/CoreText rasterizer — shadow/stroke, lower-third bar, mask clip,
  odometer).
- `Sources/Export/` — `MovieExporter` (ProRes 4444 + alpha), `PNGSequenceExporter`,
  `FCPXMLExporter`, `MotionTemplateExporter`.
- `Sources/Models/` — `KinetypeDocument`, `TextStyle`, `LowerThird`,
  `ProjectDocument` (multi-title `.kinetype`), `PresetStore`. Every model has a
  durable decoder so older saved presets/projects keep loading.
- `Sources/Views/` — the dark editor UI (`TitlesPanel`, `Inspector`,
  `BezierEditor`, `CanvasView`, `ExportPanel`, …).
- `Tests/` — easing + bezier math, FCPXML structure/escaping, rig reflow,
  exit timing, shadow/stroke, lower-third layout, mask/counter kinds,
  project/undo workflow (52 tests).
