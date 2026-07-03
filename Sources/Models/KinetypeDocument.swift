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

    public init(text: String = "LE KINÉTYPE",
                style: TextStyle = TextStyle(),
                preset: AnimationPreset = AnimationPreset.builtIns[1],
                canvasWidth: Double = 1920,
                canvasHeight: Double = 1080,
                background: RGBAColor = RGBAColor(r: 0.06, g: 0.06, b: 0.08, a: 1),
                fps: Int = 30,
                holdSeconds: Double = 1.0) {
        self.text = text
        self.style = style
        self.preset = preset
        self.canvasWidth = canvasWidth
        self.canvasHeight = canvasHeight
        self.background = background
        self.fps = fps
        self.holdSeconds = holdSeconds
    }

    public var canvasSize: CGSize { CGSize(width: canvasWidth, height: canvasHeight) }

    /// Number of animatable elements at the current text + granularity.
    public var elementCount: Int {
        Rig.elementCount(text: text, granularity: preset.granularity)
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
