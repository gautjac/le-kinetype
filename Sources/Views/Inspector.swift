import SwiftUI
import AppKit

/// The right-hand inspector: text, typography, animation, canvas.
struct Inspector: View {
    @EnvironmentObject var editor: EditorModel

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                textSection
                typographySection
                animationSection
                lowerThirdSection
                canvasSection
            }
            .padding(14)
        }
        .background(Theme.bg)
    }

    // MARK: - Text

    private var textSection: some View {
        Section(titleKey: "panel.text") {
            TextEditor(text: Binding(
                get: { editor.document.text },
                set: { editor.document.text = $0 }))
                .font(.system(size: 13))
                .frame(height: 76)
                .scrollContentBackground(.hidden)
                .padding(6)
                .background(Theme.panelHi, in: RoundedRectangle(cornerRadius: 8))
                .foregroundStyle(Theme.text)
        }
    }

    // MARK: - Typography

    private var typographySection: some View {
        Section(titleKey: "panel.typography") {
            Field(labelKey: "type.font") {
                FontPickerButton(fontName: Binding(
                    get: { editor.document.style.fontName },
                    set: { editor.document.style.fontName = $0 }),
                    fontSize: editor.document.style.fontSize)
            }
            Field(labelKey: "type.size", value: "\(Int(editor.document.style.fontSize))") {
                Slider(value: $editor.document.style.fontSize, in: 12...400)
                    .tint(Theme.accent)
            }
            Field(labelKey: "type.color") {
                ColorWell(color: Binding(
                    get: { editor.document.style.color },
                    set: { editor.document.style.color = $0 }))
            }
            Field(labelKey: "type.tracking",
                  value: String(format: "%.0f", editor.document.style.tracking)) {
                Slider(value: $editor.document.style.tracking, in: -10...40)
                    .tint(Theme.accent)
            }
            Field(labelKey: "type.lineSpacing",
                  value: String(format: "%.2f", editor.document.style.lineSpacing)) {
                Slider(value: $editor.document.style.lineSpacing, in: 0.6...2.5)
                    .tint(Theme.accent)
            }
            StackedField(labelKey: "type.alignment") {
                Picker("", selection: $editor.document.style.alignment) {
                    ForEach(TextAlignment.allCases) { a in
                        Text(LocalizedStringKey(a.labelKey)).tag(a)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            legibilityControls
        }
    }

    /// Drop shadow + stroke — the two things that keep a title legible over
    /// busy footage. Both off by default; each reveals its parameters when on.
    @ViewBuilder private var legibilityControls: some View {
        Divider().overlay(Theme.stroke)
        Toggle(isOn: $editor.document.style.shadowEnabled) {
            Text(LocalizedStringKey("type.shadow"))
                .font(.system(size: 12)).foregroundStyle(Theme.textDim)
        }
        .toggleStyle(.switch).tint(Theme.accent)
        if editor.document.style.shadowEnabled {
            Field(labelKey: "type.shadowColor") {
                ColorWell(color: $editor.document.style.shadowColor)
            }
            Field(labelKey: "type.shadowBlur",
                  value: String(format: "%.0f", editor.document.style.shadowBlur)) {
                Slider(value: $editor.document.style.shadowBlur, in: 0...40).tint(Theme.accent)
            }
            Field(labelKey: "type.shadowX",
                  value: String(format: "%.0f", editor.document.style.shadowOffsetX)) {
                Slider(value: $editor.document.style.shadowOffsetX, in: -40...40).tint(Theme.accent)
            }
            Field(labelKey: "type.shadowY",
                  value: String(format: "%.0f", editor.document.style.shadowOffsetY)) {
                Slider(value: $editor.document.style.shadowOffsetY, in: -40...40).tint(Theme.accent)
            }
        }

        Toggle(isOn: $editor.document.style.strokeEnabled) {
            Text(LocalizedStringKey("type.stroke"))
                .font(.system(size: 12)).foregroundStyle(Theme.textDim)
        }
        .toggleStyle(.switch).tint(Theme.accent)
        if editor.document.style.strokeEnabled {
            Field(labelKey: "type.strokeColor") {
                ColorWell(color: $editor.document.style.strokeColor)
            }
            Field(labelKey: "type.strokeWidth",
                  value: String(format: "%.1f", editor.document.style.strokeWidth)) {
                Slider(value: $editor.document.style.strokeWidth, in: 0...20).tint(Theme.accent)
            }
        }
    }

    // MARK: - Lower third

    private var lowerThirdSection: some View {
        Section(titleKey: "panel.lowerThird") {
            Toggle(isOn: $editor.document.lowerThird.enabled) {
                Text(LocalizedStringKey("lt.enabled"))
                    .font(.system(size: 12)).foregroundStyle(Theme.textDim)
            }
            .toggleStyle(.switch).tint(Theme.accent)

            if editor.document.lowerThird.enabled {
                StackedField(labelKey: "lt.placement") {
                    Picker("", selection: $editor.document.lowerThird.placement) {
                        ForEach(LowerThirdPlacement.allCases) { p in
                            Text(LocalizedStringKey(p.labelKey)).tag(p)
                        }
                    }
                    .pickerStyle(.segmented).labelsHidden()
                }
                StackedField(labelKey: "lt.secondary") {
                    TextField("", text: $editor.document.lowerThird.secondaryText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .padding(.horizontal, 8).padding(.vertical, 6)
                        .background(Theme.panelHi, in: RoundedRectangle(cornerRadius: 7))
                        .foregroundStyle(Theme.text)
                }
                Field(labelKey: "lt.secondarySize",
                      value: "\(Int(editor.document.lowerThird.secondaryStyle.fontSize))") {
                    Slider(value: $editor.document.lowerThird.secondaryStyle.fontSize,
                           in: 12...200).tint(Theme.accent)
                }
                Field(labelKey: "lt.secondaryColor") {
                    ColorWell(color: $editor.document.lowerThird.secondaryStyle.color)
                }
                Field(labelKey: "lt.gap",
                      value: String(format: "%.0f", editor.document.lowerThird.gap)) {
                    Slider(value: $editor.document.lowerThird.gap, in: 0...80).tint(Theme.accent)
                }
                Field(labelKey: "lt.marginX",
                      value: String(format: "%.0f", editor.document.lowerThird.marginX)) {
                    Slider(value: $editor.document.lowerThird.marginX, in: 0...800).tint(Theme.accent)
                }
                Field(labelKey: "lt.marginY",
                      value: String(format: "%.0f", editor.document.lowerThird.marginY)) {
                    Slider(value: $editor.document.lowerThird.marginY, in: 0...800).tint(Theme.accent)
                }

                Divider().overlay(Theme.stroke)
                Toggle(isOn: $editor.document.lowerThird.barEnabled) {
                    Text(LocalizedStringKey("lt.bar"))
                        .font(.system(size: 12)).foregroundStyle(Theme.textDim)
                }
                .toggleStyle(.switch).tint(Theme.accent)
                if editor.document.lowerThird.barEnabled {
                    Field(labelKey: "lt.barColor") {
                        ColorWell(color: $editor.document.lowerThird.barColor)
                    }
                    Field(labelKey: "lt.barPadX",
                          value: String(format: "%.0f", editor.document.lowerThird.barPaddingX)) {
                        Slider(value: $editor.document.lowerThird.barPaddingX, in: 0...120)
                            .tint(Theme.accent)
                    }
                    Field(labelKey: "lt.barPadY",
                          value: String(format: "%.0f", editor.document.lowerThird.barPaddingY)) {
                        Slider(value: $editor.document.lowerThird.barPaddingY, in: 0...120)
                            .tint(Theme.accent)
                    }
                    Field(labelKey: "lt.barRadius",
                          value: String(format: "%.0f", editor.document.lowerThird.barCornerRadius)) {
                        Slider(value: $editor.document.lowerThird.barCornerRadius, in: 0...40)
                            .tint(Theme.accent)
                    }
                }
            }
        }
    }

    // MARK: - Animation

    private var animationSection: some View {
        Section(titleKey: "panel.animation") {
            Field(labelKey: "anim.preset") {
                Picker("", selection: presetKindBinding) {
                    ForEach(AnimationKind.allCases) { k in
                        Text(LocalizedStringKey(k.labelKey)).tag(k)
                    }
                }
                .labelsHidden()
            }
            StackedField(labelKey: "anim.granularity") {
                Picker("", selection: $editor.document.preset.granularity) {
                    ForEach(Granularity.allCases) { g in
                        Text(LocalizedStringKey(g.labelKey)).tag(g)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            Field(labelKey: "anim.easing") {
                Picker("", selection: $editor.document.preset.easing) {
                    ForEach(Easing.allCases) { e in
                        Text(LocalizedStringKey(e.labelKey)).tag(e)
                    }
                }
                .labelsHidden()
            }
            if editor.document.preset.easing == .custom {
                BezierEditor(bezier: $editor.document.preset.bezier)
            }
            Field(labelKey: "anim.duration",
                  value: String(format: "%.2f", editor.document.preset.elementDuration)) {
                Slider(value: $editor.document.preset.elementDuration, in: 0.05...3)
                    .tint(Theme.accent)
            }
            Field(labelKey: "anim.stagger",
                  value: String(format: "%.3f", editor.document.preset.stagger)) {
                Slider(value: $editor.document.preset.stagger, in: 0...0.25)
                    .tint(Theme.accent)
            }

            // Kind-specific parameters
            let kind = editor.document.preset.kind
            if kind == .slide || kind == .rise || kind == .elasticIn {
                StackedField(labelKey: "anim.direction") {
                    Picker("", selection: $editor.document.preset.direction) {
                        ForEach(SlideDirection.allCases) { d in
                            Text(LocalizedStringKey(d.labelKey)).tag(d)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                Field(labelKey: "anim.distance",
                      value: String(format: "%.0f", editor.document.preset.distance)) {
                    Slider(value: $editor.document.preset.distance, in: 5...400)
                        .tint(Theme.accent)
                }
            }
            if kind == .scalePop || kind == .springIn {
                Field(labelKey: "anim.startScale",
                      value: String(format: "%.2f", editor.document.preset.startScale)) {
                    Slider(value: $editor.document.preset.startScale, in: 0...1)
                        .tint(Theme.accent)
                }
            }
            if kind == .rotateIn {
                Field(labelKey: "anim.startRotation",
                      value: String(format: "%.0f°", editor.document.preset.startRotation)) {
                    Slider(value: $editor.document.preset.startRotation, in: -180...180)
                        .tint(Theme.accent)
                }
            }
            if kind == .blurIn {
                Field(labelKey: "anim.startBlur",
                      value: String(format: "%.0f", editor.document.preset.startBlur)) {
                    Slider(value: $editor.document.preset.startBlur, in: 0...40)
                        .tint(Theme.accent)
                }
            }
            if editor.document.preset.easing == .spring {
                Field(labelKey: "anim.damping",
                      value: String(format: "%.2f", editor.document.preset.spring.damping)) {
                    Slider(value: $editor.document.preset.spring.damping, in: 0.1...1)
                        .tint(Theme.accent)
                }
                Field(labelKey: "anim.response",
                      value: String(format: "%.1f", editor.document.preset.spring.response)) {
                    Slider(value: $editor.document.preset.spring.response, in: 2...20)
                        .tint(Theme.accent)
                }
            }
            Field(labelKey: "anim.hold",
                  value: String(format: "%.1f", editor.document.holdSeconds)) {
                Slider(value: $editor.document.holdSeconds, in: 0...4)
                    .tint(Theme.accent)
            }

            exitControls

            Divider().overlay(Theme.stroke)
            HStack {
                Label {
                    Text(LocalizedStringKey("anim.elements"))
                } icon: {}
                    .labelStyle(.titleOnly)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textDim)
                Spacer()
                Text("\(editor.document.elementCount)")
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Theme.text)
            }
            HStack {
                Text(LocalizedStringKey("anim.total"))
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textDim)
                Spacer()
                Text(String(format: "%.2f s", editor.document.clipDuration))
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Theme.text)
            }
        }
    }

    /// The exit-phase controls — a toggle plus, when enabled, its own kind,
    /// easing, duration and stagger. The clip plays entrance → hold → exit.
    @ViewBuilder private var exitControls: some View {
        Divider().overlay(Theme.stroke)
        Toggle(isOn: $editor.document.preset.exitEnabled) {
            Text(LocalizedStringKey("anim.exit"))
                .font(.system(size: 12))
                .foregroundStyle(Theme.textDim)
        }
        .toggleStyle(.switch)
        .tint(Theme.accent)

        if editor.document.preset.exitEnabled {
            Field(labelKey: "anim.exitPreset") {
                Picker("", selection: $editor.document.preset.exitKind) {
                    ForEach(AnimationKind.allCases) { k in
                        Text(LocalizedStringKey(k.labelKey)).tag(k)
                    }
                }
                .labelsHidden()
            }
            Field(labelKey: "anim.exitEasing") {
                Picker("", selection: $editor.document.preset.exitEasing) {
                    ForEach(Easing.allCases) { e in
                        Text(LocalizedStringKey(e.labelKey)).tag(e)
                    }
                }
                .labelsHidden()
            }
            Field(labelKey: "anim.exitDuration",
                  value: String(format: "%.2f", editor.document.preset.exitDuration)) {
                Slider(value: $editor.document.preset.exitDuration, in: 0.1...3)
                    .tint(Theme.accent)
            }
            Field(labelKey: "anim.exitStagger",
                  value: String(format: "%.3f", editor.document.preset.exitStagger)) {
                Slider(value: $editor.document.preset.exitStagger, in: 0...0.25)
                    .tint(Theme.accent)
            }
        }
    }

    /// Changing the kind rebuilds a preset with that kind's defaults but keeps
    /// the current name/granularity — a fresh rig every time.
    private var presetKindBinding: Binding<AnimationKind> {
        Binding(
            get: { editor.document.preset.kind },
            set: { newKind in
                let old = editor.document.preset
                editor.document.preset = AnimationPreset(
                    name: old.name, kind: newKind, granularity: old.granularity,
                    easing: newKind.defaultEasing, spring: old.spring, bezier: old.bezier,
                    elementDuration: old.elementDuration, stagger: old.stagger,
                    direction: old.direction, distance: old.distance,
                    startScale: old.startScale, startRotation: old.startRotation,
                    startBlur: old.startBlur,
                    exitEnabled: old.exitEnabled, exitKind: old.exitKind,
                    exitEasing: old.exitEasing, exitDuration: old.exitDuration,
                    exitStagger: old.exitStagger)
            })
    }

    // MARK: - Canvas

    private var canvasSection: some View {
        Section(titleKey: "panel.canvas") {
            Field(labelKey: "canvas.size") {
                Picker("", selection: canvasPresetBinding) {
                    Text(LocalizedStringKey("canvas.preset.1080")).tag(0)
                    Text(LocalizedStringKey("canvas.preset.4k")).tag(1)
                    Text(LocalizedStringKey("canvas.preset.square")).tag(2)
                    Text(LocalizedStringKey("canvas.preset.vertical")).tag(3)
                }
                .labelsHidden()
            }
            StackedField(labelKey: "canvas.fps") {
                Picker("", selection: $editor.document.fps) {
                    ForEach([24, 25, 30, 50, 60], id: \.self) { f in
                        Text("\(f)").tag(f)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            Field(labelKey: "canvas.background") {
                ColorWell(color: Binding(
                    get: { editor.document.background },
                    set: { editor.document.background = $0 }))
            }

            Divider().overlay(Theme.stroke)
            Toggle(isOn: $editor.showSafeGuides) {
                Text(LocalizedStringKey("canvas.safeGuides"))
                    .font(.system(size: 12)).foregroundStyle(Theme.textDim)
            }
            .toggleStyle(.switch).tint(Theme.accent)

            Field(labelKey: "canvas.reference") {
                HStack(spacing: 6) {
                    Button {
                        editor.importReferenceImage()
                    } label: {
                        Text(LocalizedStringKey(editor.referenceImage == nil
                                                ? "canvas.reference.choose" : "canvas.reference.change"))
                            .font(.system(size: 11))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(Theme.panelHi, in: RoundedRectangle(cornerRadius: 7))
                            .foregroundStyle(Theme.text)
                    }
                    .buttonStyle(.plain)
                    if editor.referenceImage != nil {
                        Button { editor.clearReferenceImage() } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .bold))
                                .frame(width: 24, height: 24)
                                .background(Theme.panelHi, in: RoundedRectangle(cornerRadius: 7))
                                .foregroundStyle(Theme.textDim)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            if editor.referenceImage != nil {
                Field(labelKey: "canvas.referenceOpacity",
                      value: String(format: "%.0f%%", editor.referenceOpacity * 100)) {
                    Slider(value: $editor.referenceOpacity, in: 0...1).tint(Theme.accent)
                }
            }
        }
    }

    private var canvasPresetBinding: Binding<Int> {
        Binding(
            get: {
                let w = editor.document.canvasWidth, h = editor.document.canvasHeight
                if w == 3840 { return 1 }
                if w == 1080 && h == 1080 { return 2 }
                if w == 1080 && h == 1920 { return 3 }
                return 0
            },
            set: { tag in
                switch tag {
                case 1: editor.document.canvasWidth = 3840; editor.document.canvasHeight = 2160
                case 2: editor.document.canvasWidth = 1080; editor.document.canvasHeight = 1080
                case 3: editor.document.canvasWidth = 1080; editor.document.canvasHeight = 1920
                default: editor.document.canvasWidth = 1920; editor.document.canvasHeight = 1080
                }
            })
    }
}
