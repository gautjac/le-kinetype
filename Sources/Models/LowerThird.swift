import Foundation

/// Where a lower-third block sits in the frame.
public enum LowerThirdPlacement: String, CaseIterable, Codable, Sendable, Identifiable {
    case lowerLeft
    case lowerCenter
    public var id: String { rawValue }
    public var labelKey: String { "lt.placement.\(rawValue)" }
}

/// A documentary lower-third: an optional secondary "role" line beneath the
/// primary "name" line, positioned in the lower third of the frame, with an
/// optional rounded background bar for legibility.
///
/// The secondary line is laid out as additional rig elements (continuing the
/// stagger indices), so the name animates in and the role follows — the classic
/// cascade — and both honor the same exit.
public struct LowerThird: Codable, Sendable, Equatable {
    /// Turns the whole lower-third mode on: repositions the block low and left/
    /// center, reveals the role line and the bar.
    public var enabled: Bool

    /// The role / subtitle line (e.g. "Auteur-compositeur-interprète").
    public var secondaryText: String
    /// Independent style for the role line (usually smaller and lighter).
    public var secondaryStyle: TextStyle
    /// Vertical gap between the name and role lines, in points.
    public var gap: Double

    public var placement: LowerThirdPlacement
    /// Inset from the left edge (lower-left placement) in points.
    public var marginX: Double
    /// Inset from the bottom edge in points.
    public var marginY: Double

    /// Background bar behind the text block.
    public var barEnabled: Bool
    public var barColor: RGBAColor
    public var barPaddingX: Double
    public var barPaddingY: Double
    public var barCornerRadius: Double

    public init(enabled: Bool = false,
                secondaryText: String = "",
                secondaryStyle: TextStyle = LowerThird.defaultSecondaryStyle,
                gap: Double = 14,
                placement: LowerThirdPlacement = .lowerLeft,
                marginX: Double = 150,
                marginY: Double = 150,
                barEnabled: Bool = true,
                barColor: RGBAColor = RGBAColor(r: 0, g: 0, b: 0, a: 0.5),
                barPaddingX: Double = 32,
                barPaddingY: Double = 22,
                barCornerRadius: Double = 8) {
        self.enabled = enabled
        self.secondaryText = secondaryText
        self.secondaryStyle = secondaryStyle
        self.gap = gap
        self.placement = placement
        self.marginX = marginX
        self.marginY = marginY
        self.barEnabled = barEnabled
        self.barColor = barColor
        self.barPaddingX = barPaddingX
        self.barPaddingY = barPaddingY
        self.barCornerRadius = barCornerRadius
    }

    /// A sensible role-line style: smaller, lighter, and left-aligned to sit
    /// under the name.
    public static var defaultSecondaryStyle: TextStyle {
        TextStyle(fontName: "Helvetica Neue", fontSize: 40,
                  color: RGBAColor(r: 0.85, g: 0.85, b: 0.88, a: 1),
                  tracking: 1, lineSpacing: 1.0, alignment: .leading)
    }

    private enum CodingKeys: String, CodingKey {
        case enabled, secondaryText, secondaryStyle, gap, placement
        case marginX, marginY, barEnabled, barColor
        case barPaddingX, barPaddingY, barCornerRadius
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? false
        secondaryText = try c.decodeIfPresent(String.self, forKey: .secondaryText) ?? ""
        secondaryStyle = try c.decodeIfPresent(TextStyle.self, forKey: .secondaryStyle)
            ?? LowerThird.defaultSecondaryStyle
        gap = try c.decodeIfPresent(Double.self, forKey: .gap) ?? 14
        placement = try c.decodeIfPresent(LowerThirdPlacement.self, forKey: .placement) ?? .lowerLeft
        marginX = try c.decodeIfPresent(Double.self, forKey: .marginX) ?? 150
        marginY = try c.decodeIfPresent(Double.self, forKey: .marginY) ?? 150
        barEnabled = try c.decodeIfPresent(Bool.self, forKey: .barEnabled) ?? true
        barColor = try c.decodeIfPresent(RGBAColor.self, forKey: .barColor)
            ?? RGBAColor(r: 0, g: 0, b: 0, a: 0.5)
        barPaddingX = try c.decodeIfPresent(Double.self, forKey: .barPaddingX) ?? 32
        barPaddingY = try c.decodeIfPresent(Double.self, forKey: .barPaddingY) ?? 22
        barCornerRadius = try c.decodeIfPresent(Double.self, forKey: .barCornerRadius) ?? 8
    }
}
