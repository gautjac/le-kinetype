import Foundation
import CoreGraphics

/// Generates a Final Cut Pro `.fcpxml` (v1.11) containing a Basic Title whose
/// transform (position, scale), opacity, and rotation are keyframed to
/// approximate the kinetic design.
///
/// FCP's built-in Basic Title animates the *whole* text block, not per-glyph, so
/// this export samples the design's **aggregate** motion — the average element
/// state over time — into keyframes on one title. It drops onto a timeline as a
/// fully editable native title. For per-character fidelity, use the ProRes 4444
/// render (which bakes every glyph). This is documented honestly in the app.
///
/// Keyframe interpolation flags map our easing families onto FCP's `interp` /
/// `curve` attributes:
///   • linear → interp="linear"
///   • ease* / spring / elastic / back are baked as densely-sampled linear
///     keyframes so the *shape* is preserved even though FCP only exposes a few
///     interpolation modes. (Sampling density is `sampleHz`.)
public struct FCPXMLExporter {

    public struct Options {
        /// Keyframe sampling rate for eased curves (Hz). Higher = smoother but
        /// larger files.
        public var sampleHz: Double = 30
        public init() {}
    }

    public let document: KinetypeDocument
    public var options: Options

    public init(document: KinetypeDocument, options: Options = Options()) {
        self.document = document
        self.options = options
    }

    /// Produce the FCPXML string.
    public func xmlString() -> String {
        let d = document
        let (frameDuration, timebase) = frameDurationString(fps: d.fps)
        let totalFrames = d.frameCount
        let clipDur = "\(totalFrames * (timebase / d.fps))/\(timebase)s"

        let w = Int(d.canvasWidth)
        let h = Int(d.canvasHeight)
        let colorSpace = "1-1-1 (Rec. 709)"

        // Sample the aggregate motion into keyframes.
        let posKeys = positionKeyframes()
        let scaleKeys = scaleKeyframes()
        let opacityKeys = opacityKeyframes()
        let rotationKeys = rotationKeyframes()

        let textColor = d.style.color
        let colorStr = String(format: "%.4f %.4f %.4f %.4f",
                              textColor.r, textColor.g, textColor.b, textColor.a)

        let alignmentStr: String
        switch d.style.alignment {
        case .leading:  alignmentStr = "left"
        case .center:   alignmentStr = "center"
        case .trailing: alignmentStr = "right"
        }

        let escapedText = Self.xmlEscape(d.text)
        let title = Self.xmlEscape(presetTitle())

        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE fcpxml>
        <fcpxml version="1.11">
            <resources>
                <format id="r1" name="FFVideoFormat\(h)p\(d.fps)" frameDuration="\(frameDuration)" width="\(w)" height="\(h)" colorSpace="\(colorSpace)"/>
                <effect id="r2" name="Basic Title" uid=".../Titles.localized/Bumper:Opener.localized/Basic Title.localized/Basic Title.moti"/>
            </resources>
            <library>
                <event name="Le Kinétype">
                    <project name="\(title)">
                        <sequence format="r1" duration="\(clipDur)" tcStart="0s" tcFormat="NDF" audioLayout="stereo" audioRate="48k">
                            <spine>
                                <title ref="r2" name="\(title)" offset="0s" duration="\(clipDur)" start="0s">
                                    <param name="Position" key="9999/999166631/999166633/1/100/101">
                                        <keyframeAnimation>
        \(posKeys)
                                        </keyframeAnimation>
                                    </param>
                                    <param name="Scale" key="9999/999166631/999166633/1/100/102">
                                        <keyframeAnimation>
        \(scaleKeys)
                                        </keyframeAnimation>
                                    </param>
                                    <param name="Rotation" key="9999/999166631/999166633/1/100/103">
                                        <keyframeAnimation>
        \(rotationKeys)
                                        </keyframeAnimation>
                                    </param>
                                    <param name="Opacity" key="9999/999166631/999166633/2/354/1000/1044">
                                        <keyframeAnimation>
        \(opacityKeys)
                                        </keyframeAnimation>
                                    </param>
                                    <text>
                                        <text-style ref="ts1">\(escapedText)</text-style>
                                    </text>
                                    <text-style-def id="ts1">
                                        <text-style font="\(Self.xmlEscape(d.style.fontName))" fontSize="\(Int(d.style.fontSize))" fontFace="Regular" fontColor="\(colorStr)" alignment="\(alignmentStr)" kerning="\(d.style.tracking)"/>
                                    </text-style-def>
                                </title>
                            </spine>
                        </sequence>
                    </project>
                </event>
            </library>
        </fcpxml>
        """
    }

    /// Write the FCPXML to `url`. Returns the URL on success.
    @discardableResult
    public func write(to url: URL) throws -> URL {
        try xmlString().data(using: .utf8)!.write(to: url, options: .atomic)
        return url
    }

    // MARK: - Keyframe sampling

    /// Sample times (seconds) across the clip at `sampleHz`, always including the
    /// exact start and end.
    func sampleTimes() -> [Double] {
        let dur = document.clipDuration
        let step = 1.0 / max(options.sampleHz, 1)
        var ts: [Double] = []
        var t = 0.0
        while t < dur {
            ts.append(t)
            t += step
        }
        ts.append(dur)
        return ts
    }

    /// The aggregate (mean) element state at `time`, used to drive the single
    /// title's whole-block keyframes.
    func aggregateState(at time: Double) -> ElementState {
        let count = document.elementCount
        guard count > 0 else { return .identity }
        let animator = Animator(preset: document.preset,
                                elementCount: count,
                                holdSeconds: document.holdSeconds)
        var op = 0.0, ox = 0.0, oy = 0.0, sc = 0.0, rot = 0.0, bl = 0.0
        for i in 0..<count {
            let s = animator.state(index: i, time: time)
            op += s.opacity; ox += s.offset.width; oy += s.offset.height
            sc += s.scale; rot += s.rotation; bl += s.blur
        }
        let n = Double(count)
        return ElementState(opacity: op / n,
                            offset: CGSize(width: ox / n, height: oy / n),
                            scale: sc / n, rotation: rot / n, blur: bl / n)
    }

    private func timeString(_ t: Double) -> String {
        let timebase = 90000
        let frames = Int((t * Double(timebase)).rounded())
        return "\(frames)/\(timebase)s"
    }

    private func positionKeyframes() -> String {
        // FCP "Position" is in points relative to canvas center; y is up.
        sampleTimes().map { t in
            let s = aggregateState(at: t)
            let x = s.offset.width
            let y = -s.offset.height   // screen y-down → FCP y-up
            // Position rejects the `interp` attribute (FCP drops the param if present).
            return "                    <keyframe time=\"\(timeString(t))\" value=\"\(fmt(x)) \(fmt(y))\"/>"
        }.joined(separator: "\n")
    }

    private func scaleKeyframes() -> String {
        sampleTimes().map { t in
            let s = aggregateState(at: t)
            let pct = s.scale * 100
            return "                    <keyframe time=\"\(timeString(t))\" value=\"\(fmt(pct)) \(fmt(pct))\" interp=\"linear\"/>"
        }.joined(separator: "\n")
    }

    private func rotationKeyframes() -> String {
        sampleTimes().map { t in
            let s = aggregateState(at: t)
            // Rotation rejects the `interp` attribute (FCP drops the param if present).
            return "                    <keyframe time=\"\(timeString(t))\" value=\"\(fmt(s.rotation))\"/>"
        }.joined(separator: "\n")
    }

    private func opacityKeyframes() -> String {
        sampleTimes().map { t in
            let s = aggregateState(at: t)
            let pct = min(max(s.opacity, 0), 1) * 100
            return "                    <keyframe time=\"\(timeString(t))\" value=\"\(fmt(pct))\" interp=\"linear\"/>"
        }.joined(separator: "\n")
    }

    private func fmt(_ v: Double) -> String {
        String(format: "%.3f", v)
    }

    private func presetTitle() -> String {
        let name = document.preset.name
        let short = document.text.replacingOccurrences(of: "\n", with: " ")
        let trimmed = short.count > 24 ? String(short.prefix(24)) + "…" : short
        return "\(trimmed) — \(name)"
    }

    /// FCP frame durations use a rational form over a 90000/... timebase family.
    private func frameDurationString(fps: Int) -> (String, Int) {
        // Use a timebase that is a clean multiple of common frame rates.
        switch fps {
        case 24: return ("1001/24000s", 90000)
        case 25: return ("1/25s", 90000)
        case 30: return ("1/30s", 90000)
        case 50: return ("1/50s", 90000)
        case 60: return ("1/60s", 90000)
        default: return ("1/\(fps)s", 90000)
        }
    }

    // MARK: - XML escape

    static func xmlEscape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
         .replacingOccurrences(of: "<", with: "&lt;")
         .replacingOccurrences(of: ">", with: "&gt;")
         .replacingOccurrences(of: "\"", with: "&quot;")
         .replacingOccurrences(of: "'", with: "&apos;")
    }
}
