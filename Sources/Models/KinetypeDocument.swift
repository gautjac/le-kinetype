import Foundation
import CoreGraphics

/// The full state of a kinetic-title design.
public struct KinetypeDocument: Codable, Sendable, Equatable {
    public var text: String
    public var style: TextStyle
    public var preset: AnimationPreset
    /// Canvas size in points (also the export pixel size at scale 1).
    public var canvasWidth: Double
    public var canvasHeight: Double
    /// Background color for previews and opaque exports. Alpha-aware exports
    /// (ProRes 4444, PNG) ignore this and render transparent.
    public var background: RGBAColor
    /// Frames per second for playback and export.
    public var fps: Int
    /// A tail hold (seconds) after the last element finishes, so the finished
    /// title lingers before the clip ends.
    public var holdSeconds: Double
    /// Optional lower-third: a secondary role line + background bar, placed low.
    public var lowerThird: LowerThird

    public init(text: String = "LE KINÉTYPE",
                style: TextStyle = TextStyle(),
                preset: AnimationPreset = AnimationPreset.builtIns[1],
                canvasWidth: Double = 1920,
                canvasHeight: Double = 1080,
                background: RGBAColor = RGBAColor(r: 0.06, g: 0.06, b: 0.08, a: 1),
                fps: Int = 30,
                holdSeconds: Double = 1.0,
                lowerThird: LowerThird = LowerThird()) {
        self.text = text
        self.style = style
        self.preset = preset
        self.canvasWidth = canvasWidth
        self.canvasHeight = canvasHeight
        self.background = background
        self.fps = fps
        self.holdSeconds = holdSeconds
        self.lowerThird = lowerThird
    }

    private enum CodingKeys: String, CodingKey {
        case text, style, preset, canvasWidth, canvasHeight
        case background, fps, holdSeconds, lowerThird
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        text = try c.decodeIfPresent(String.self, forKey: .text) ?? "LE KINÉTYPE"
        style = try c.decodeIfPresent(TextStyle.self, forKey: .style) ?? TextStyle()
        preset = try c.decodeIfPresent(AnimationPreset.self, forKey: .preset)
            ?? AnimationPreset.builtIns[1]
        canvasWidth = try c.decodeIfPresent(Double.self, forKey: .canvasWidth) ?? 1920
        canvasHeight = try c.decodeIfPresent(Double.self, forKey: .canvasHeight) ?? 1080
        background = try c.decodeIfPresent(RGBAColor.self, forKey: .background)
            ?? RGBAColor(r: 0.06, g: 0.06, b: 0.08, a: 1)
        fps = try c.decodeIfPresent(Int.self, forKey: .fps) ?? 30
        holdSeconds = try c.decodeIfPresent(Double.self, forKey: .holdSeconds) ?? 1.0
        lowerThird = try c.decodeIfPresent(LowerThird.self, forKey: .lowerThird) ?? LowerThird()
    }

    public var canvasSize: CGSize { CGSize(width: canvasWidth, height: canvasHeight) }

    /// Number of animatable elements at the current text + granularity. In
    /// lower-third mode the secondary role line adds its own elements, which
    /// continue the stagger — the name animates, then the role follows.
    public var elementCount: Int {
        var n = Rig.elementCount(text: text, granularity: preset.granularity)
        if lowerThird.enabled && !lowerThird.secondaryText.isEmpty {
            n += Rig.elementCount(text: lowerThird.secondaryText,
                                  granularity: preset.granularity)
        }
        return n
    }

    /// Total animation time (last element finishes) — the rig-reflowed duration.
    public var animationDuration: Double {
        preset.totalDuration(elementCount: elementCount)
    }

    /// Full clip duration: entrance + tail hold + exit (when the exit is enabled).
    public var clipDuration: Double {
        animationDuration + max(holdSeconds, 0)
            + preset.exitTotalDuration(elementCount: elementCount)
    }

    public var frameCount: Int {
        max(Int((clipDuration * Double(fps)).rounded()), 1)
    }
}
