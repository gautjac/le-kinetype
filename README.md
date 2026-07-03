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
  blur-in, rotate-in. Each exposes real parameters (per-element duration,
  stagger, easing curve, direction, distance, start scale/rotation/blur, spring
  damping/response). Edit the text or size and the rig **re-times and re-flows**
  automatically across the new element count.
- **Live playback** driven by the same renderer the exporters use — what you see
  is what exports.
- **Preset library** — save/load your own presets (Codable JSON in Application
  Support).

## Exports

| Path | What it is | Fidelity |
|------|------------|----------|
| **ProRes 4444 `.mov` (alpha)** | Frame-by-frame AVFoundation render, transparent background. | **Exact.** Every glyph baked. Guaranteed path — drop it over footage. |
| **FCPXML title** | Valid `.fcpxml` v1.11 with a native, editable Basic Title. Position / Scale / Rotation / Opacity are keyframed. | Aggregate whole-block motion (FCP's Basic Title animates the block, not per-glyph). Editable on the timeline. |
| **Motion template `.moti`** | Installs a Titles template under `~/Movies/Motion Templates.localized/Titles/Le Kinétype/`. | Shows in FCP's Titles browser with an editable text parameter. **Per-glyph kinetic animation is NOT reproduced** — the `.moti` format is undocumented; the template is derived from Apple's shipping "Text" title. |
| **PNG sequence (alpha)** | Numbered transparent PNG frames. | Exact, for image-sequence pipelines. |

The app is honest about this in its UI: for exact animation, use ProRes 4444 or
FCPXML.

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

- `Sources/Animation/` — `Easing` (pure eased-curve math), `AnimationPreset`,
  `Rig` (CoreText layout + element split/reflow), `Animator` (per-element state
  over time), `FrameRenderer` (the single CoreGraphics/CoreText rasterizer).
- `Sources/Export/` — `MovieExporter` (ProRes 4444 + alpha), `PNGSequenceExporter`,
  `FCPXMLExporter`, `MotionTemplateExporter`.
- `Sources/Models/` — `KinetypeDocument`, `TextStyle`, `PresetStore`.
- `Sources/Views/` — the dark editor UI.
- `Tests/` — easing math, FCPXML structure/escaping, rig reflow.
