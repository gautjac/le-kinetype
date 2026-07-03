import Foundation
import CoreGraphics

/// Generates a Final Cut Pro `.fcpxml` that reproduces the design **per glyph**,
/// natively and editably — closing the gap the aggregate `FCPXMLExporter` can't.
///
/// FCP's Basic Title animates the whole text block, so one title can only carry
/// the block's average motion. This exporter instead emits **one native Basic
/// Title per rig element** (character / word / line, primary *and* lower-third
/// secondary runs), positioned at the glyph's laid-out home and carrying that
/// element's own Position / Scale / Rotation / Opacity keyframes straight from
/// the `Animator`. The titles are connected clips on stacked lanes over a spine
/// gap, so they all play together.
///
/// Fidelity: Position / Scale / Rotation / Opacity are exact and editable — i.e.
/// every transform-driven preset (fade, rise, slide, scale-pop, spring, elastic,
/// typewriter, rotate). Effects that aren't a transform on a static title —
/// blur-in (Gaussian), mask-reveal (clip) and counter-roll (changing glyph
/// content) — cannot be represented here; use ProRes 4444 for those.
public struct GlyphFCPXMLExporter {

    public struct Options {
        /// Round position/scale/rotation to this many decimals (also collapses
        /// jitter so constant runs dedupe cleanly).
        public var decimals: Int = 3
        public init() {}
    }

    public let document: KinetypeDocument
    public var options: Options

    public init(document: KinetypeDocument, options: Options = Options()) {
        self.document = document
        self.options = options
    }

    private static let timebase = 90000

    public func xmlString() -> String {
        let d = document
        let (frameDuration, _) = frameDurationString(fps: d.fps)
        let clipDur = clipDurationString()
        let w = Int(d.canvasWidth), h = Int(d.canvasHeight)

        let elements = Rig.layout(document: d)
        let animator = Animator(preset: d.preset,
                                elementCount: d.elementCount,
                                holdSeconds: d.holdSeconds)
        let times = sampleTimes()

        let titles = elements.enumerated().map { (i, el) -> String in
            titleXML(element: el, lane: i + 1, index: i,
                     animator: animator, times: times, clipDur: clipDur)
        }.joined(separator: "\n")

        let projectName = Self.escape(presetTitle())

        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE fcpxml>
        <fcpxml version="1.11">
            <resources>
                <format id="r1" name="FFVideoFormat\(h)p\(d.fps)" frameDuration="\(frameDuration)" width="\(w)" height="\(h)" colorSpace="1-1-1 (Rec. 709)"/>
                <effect id="r2" name="Basic Title" uid=".../Titles.localized/Bumper:Opener.localized/Basic Title.localized/Basic Title.moti"/>
            </resources>
            <library>
                <event name="Le Kinétype">
                    <project name="\(projectName)">
                        <sequence format="r1" duration="\(clipDur)" tcStart="0s" tcFormat="NDF" audioLayout="stereo" audioRate="48k">
                            <spine>
                                <gap name="\(projectName)" offset="0s" start="0s" duration="\(clipDur)">
        \(titles)
                                </gap>
                            </spine>
                        </sequence>
                    </project>
                </event>
            </library>
        </fcpxml>
        """
    }

    @discardableResult
    public func write(to url: URL) throws -> URL {
        try xmlString().data(using: .utf8)!.write(to: url, options: .atomic)
        return url
    }

    // MARK: - One title per element

    private func titleXML(element el: LayoutElement, lane: Int, index: Int,
                          animator: Animator, times: [Double], clipDur: String) -> String {
        let style = el.run == .secondary ? document.lowerThird.secondaryStyle : document.style
        let W = document.canvasWidth, H = document.canvasHeight
        // Glyph home center → FCP points, center origin, y up.
        let baseX = el.frame.midX - W / 2
        let baseY = H / 2 - el.frame.midY

        // Sample every param at every frame, then collapse constant runs.
        var pos: [(Double, String)] = []
        var scale: [(Double, String)] = []
        var rot: [(Double, String)] = []
        var opacity: [(Double, String)] = []
        for t in times {
            let s = animator.state(index: el.index, time: t)
            pos.append((t, "\(fmt(baseX + s.offset.width)) \(fmt(baseY - s.offset.height))"))
            // adjust-transform scale is a fraction (1 = 100%); adjust-blend
            // amount (opacity) is 0–1.
            scale.append((t, "\(fmt(s.scale)) \(fmt(s.scale))"))
            rot.append((t, fmt(s.rotation)))
            opacity.append((t, fmt(min(max(s.opacity, 0), 1))))
        }

        let colorStr = String(format: "%.4f %.4f %.4f %.4f",
                              style.color.r, style.color.g, style.color.b, style.color.a)
        let tsID = "ts\(index)"
        let name = Self.escape("G\(index)·\(el.string)")

        // Transform via the standard clip transform (adjust-transform) and
        // opacity via adjust-blend — the Basic Title's internal published
        // Scale/Rotation/Opacity params aren't reliably keyframable, but every
        // clip's transform is. Per the DTD these follow text/text-style-def.
        return """
                                    <title ref="r2" lane="\(lane)" offset="0s" name="\(name)" start="0s" duration="\(clipDur)">
                                        <text>
                                            <text-style ref="\(tsID)">\(Self.escape(el.string))</text-style>
                                        </text>
                                        <text-style-def id="\(tsID)">
                                            <text-style font="\(Self.escape(style.fontName))" fontSize="\(Int(style.fontSize))" fontFace="Regular" fontColor="\(colorStr)" alignment="center" kerning="\(fmt(style.tracking))"/>
                                        </text-style-def>
                                        <adjust-transform>
                                            <param name="position">
                                                <keyframeAnimation>
        \(keyframes(dedupe(pos)))
                                                </keyframeAnimation>
                                            </param>
                                            <param name="scale">
                                                <keyframeAnimation>
        \(keyframes(dedupe(scale)))
                                                </keyframeAnimation>
                                            </param>
                                            <param name="rotation">
                                                <keyframeAnimation>
        \(keyframes(dedupe(rot)))
                                                </keyframeAnimation>
                                            </param>
                                        </adjust-transform>
                                        <adjust-blend amount="1">
                                            <param name="amount">
                                                <keyframeAnimation>
        \(keyframes(dedupe(opacity)))
                                                </keyframeAnimation>
                                            </param>
                                        </adjust-blend>
                                    </title>
        """
    }

    // MARK: - Keyframes

    /// Collapse runs of equal values to their endpoints (linear interp between
    /// dense per-frame samples reproduces the curve; constant head/tail need
    /// only two points).
    private func dedupe(_ pts: [(Double, String)]) -> [(Double, String)] {
        guard pts.count > 2 else { return pts }
        var out: [(Double, String)] = []
        for i in 0..<pts.count {
            if i == 0 || i == pts.count - 1
                || pts[i].1 != pts[i - 1].1 || pts[i].1 != pts[i + 1].1 {
                out.append(pts[i])
            }
        }
        return out
    }

    private func keyframes(_ pts: [(Double, String)]) -> String {
        // No `interp` attribute: FCP's Basic Title Position/Rotation params reject
        // it and drop the whole animation. With per-frame samples the default
        // interpolation reproduces the curve anyway.
        pts.map { (t, v) in
            "                    <keyframe time=\"\(timeString(t))\" value=\"\(v)\"/>"
        }.joined(separator: "\n")
    }

    // MARK: - Time helpers

    /// Frame-accurate sample times across the clip, always including the end.
    func sampleTimes() -> [Double] {
        let fps = max(document.fps, 1)
        let n = max(document.frameCount, 1)
        var ts = (0...n).map { Double($0) / Double(fps) }
        let end = document.clipDuration
        if let last = ts.last, abs(last - end) > 1e-6 { ts.append(end) }
        return ts
    }

    private func timeString(_ t: Double) -> String {
        let frames = Int((t * Double(Self.timebase)).rounded())
        return "\(frames)/\(Self.timebase)s"
    }

    private func clipDurationString() -> String {
        let fps = document.fps
        let frames = document.frameCount
        return "\(frames * (Self.timebase / fps))/\(Self.timebase)s"
    }

    private func frameDurationString(fps: Int) -> (String, Int) {
        switch fps {
        case 24: return ("1001/24000s", Self.timebase)
        case 25: return ("1/25s", Self.timebase)
        case 30: return ("1/30s", Self.timebase)
        case 50: return ("1/50s", Self.timebase)
        case 60: return ("1/60s", Self.timebase)
        default: return ("1/\(fps)s", Self.timebase)
        }
    }

    private func fmt(_ v: Double) -> String {
        String(format: "%.\(options.decimals)f", v)
    }

    private func presetTitle() -> String {
        let short = document.text.replacingOccurrences(of: "\n", with: " ")
        let trimmed = short.count > 24 ? String(short.prefix(24)) + "…" : short
        return "\(trimmed) — \(document.preset.name) (par glyphe)"
    }

    static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
         .replacingOccurrences(of: "<", with: "&lt;")
         .replacingOccurrences(of: ">", with: "&gt;")
         .replacingOccurrences(of: "\"", with: "&quot;")
         .replacingOccurrences(of: "'", with: "&apos;")
    }
}
