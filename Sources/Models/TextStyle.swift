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
public struct TextStyle: Codable, Sendable, Equatable {
    public var fontName: String
    public var fontSize: Double
    public var color: RGBAColor
    /// Extra letter spacing (tracking) in points.
    public var tracking: Double
    /// Line spacing multiple (1 = default leading).
    public var lineSpacing: Double
    public var alignment: TextAlignment

    public init(fontName: String = "Helvetica Neue",
                fontSize: Double = 96,
                color: RGBAColor = .white,
                tracking: Double = 0,
                lineSpacing: Double = 1.0,
                alignment: TextAlignment = .center) {
        self.fontName = fontName
        self.fontSize = fontSize
        self.color = color
        self.tracking = tracking
        self.lineSpacing = lineSpacing
        self.alignment = alignment
    }
}
