import Foundation
import CoreGraphics

/// Alignment for the composed text block.
public enum TextAlignment: String, CaseIterable, Codable, Sendable, Identifiable {
    case leading, center, trailing
    public var id: String { rawValue }
    public var labelKey: String { "align.\(rawValue)" }
}

/// An RGBA color stored as plain doubles so it is `Codable`/`Sendable` without
/// dragging SwiftUI or AppKit into the model layer.
public struct RGBAColor: Codable, Sendable, Equatable {
    public var r: Double, g: Double, b: Double, a: Double
    public init(r: Double, g: Double, b: Double, a: Double = 1) {
        self.r = r; self.g = g; self.b = b; self.a = a
    }
    public static let white = RGBAColor(r: 1, g: 1, b: 1)
    public static let black = RGBAColor(r: 0, g: 0, b: 0)
}

/// The typographic style of the composed line(s).
///
/// Decoding is hand-written so documents saved by earlier versions — which lack
/// the shadow/stroke keys — still load, defaulting the new fields.
public struct TextStyle: Codable, Sendable, Equatable {
    public var fontName: String
    public var fontSize: Double
    public var color: RGBAColor
    /// Extra letter spacing (tracking) in points.
    public var tracking: Double
    /// Line spacing multiple (1 = default leading).
    public var lineSpacing: Double
    public var alignment: TextAlignment

    // MARK: Drop shadow — legibility over busy footage.
    public var shadowEnabled: Bool
    public var shadowColor: RGBAColor
    /// Shadow blur radius in points.
    public var shadowBlur: Double
    /// Shadow offset in points; positive Y is *down* (screen space).
    public var shadowOffsetX: Double
    public var shadowOffsetY: Double

    // MARK: Stroke (outline) — separates text from the background.
    public var strokeEnabled: Bool
    public var strokeColor: RGBAColor
    /// Stroke width in points (outline is centered on the glyph edge).
    public var strokeWidth: Double

    public init(fontName: String = "Helvetica Neue",
                fontSize: Double = 96,
                color: RGBAColor = .white,
                tracking: Double = 0,
                lineSpacing: Double = 1.0,
                alignment: TextAlignment = .center,
                shadowEnabled: Bool = false,
                shadowColor: RGBAColor = RGBAColor(r: 0, g: 0, b: 0, a: 0.6),
                shadowBlur: Double = 8,
                shadowOffsetX: Double = 0,
                shadowOffsetY: Double = 6,
                strokeEnabled: Bool = false,
                strokeColor: RGBAColor = .black,
                strokeWidth: Double = 3) {
        self.fontName = fontName
        self.fontSize = fontSize
        self.color = color
        self.tracking = tracking
        self.lineSpacing = lineSpacing
        self.alignment = alignment
        self.shadowEnabled = shadowEnabled
        self.shadowColor = shadowColor
        self.shadowBlur = shadowBlur
        self.shadowOffsetX = shadowOffsetX
        self.shadowOffsetY = shadowOffsetY
        self.strokeEnabled = strokeEnabled
        self.strokeColor = strokeColor
        self.strokeWidth = strokeWidth
    }

    private enum CodingKeys: String, CodingKey {
        case fontName, fontSize, color, tracking, lineSpacing, alignment
        case shadowEnabled, shadowColor, shadowBlur, shadowOffsetX, shadowOffsetY
        case strokeEnabled, strokeColor, strokeWidth
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        fontName = try c.decodeIfPresent(String.self, forKey: .fontName) ?? "Helvetica Neue"
        fontSize = try c.decodeIfPresent(Double.self, forKey: .fontSize) ?? 96
        color = try c.decodeIfPresent(RGBAColor.self, forKey: .color) ?? .white
        tracking = try c.decodeIfPresent(Double.self, forKey: .tracking) ?? 0
        lineSpacing = try c.decodeIfPresent(Double.self, forKey: .lineSpacing) ?? 1.0
        alignment = try c.decodeIfPresent(TextAlignment.self, forKey: .alignment) ?? .center
        shadowEnabled = try c.decodeIfPresent(Bool.self, forKey: .shadowEnabled) ?? false
        shadowColor = try c.decodeIfPresent(RGBAColor.self, forKey: .shadowColor)
            ?? RGBAColor(r: 0, g: 0, b: 0, a: 0.6)
        shadowBlur = try c.decodeIfPresent(Double.self, forKey: .shadowBlur) ?? 8
        shadowOffsetX = try c.decodeIfPresent(Double.self, forKey: .shadowOffsetX) ?? 0
        shadowOffsetY = try c.decodeIfPresent(Double.self, forKey: .shadowOffsetY) ?? 6
        strokeEnabled = try c.decodeIfPresent(Bool.self, forKey: .strokeEnabled) ?? false
        strokeColor = try c.decodeIfPresent(RGBAColor.self, forKey: .strokeColor) ?? .black
        strokeWidth = try c.decodeIfPresent(Double.self, forKey: .strokeWidth) ?? 3
    }
}
