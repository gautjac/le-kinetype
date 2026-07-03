import Foundation

/// Which visual property family a preset drives. Used to pick sensible export
/// keyframes and to describe the preset in the UI.
public enum AnimationKind: String, CaseIterable, Codable, Sendable, Identifiable {
    case fade        // opacity 0 → 1
    case rise        // slide up + fade
    case slide       // slide in from a direction + fade
    case scalePop    // scale 0 → 1 (+ fade)
    case springIn    // scale with spring overshoot
    case elasticIn   // position/scale with elastic overshoot
    case typewriter  // reveal element-by-element (opacity step)
    case blurIn      // blur → sharp (+ fade)
    case rotateIn    // rotate + fade
    case maskReveal  // glyphs rise from behind a clipped line box
    case counterRoll // per-digit numeric odometer

    public var id: String { rawValue }

    public var labelKey: String { "preset.\(rawValue)" }

    /// A default easing that flatters this kind, used when a preset is created.
    public var defaultEasing: Easing {
        switch self {
        case .fade:        return .easeInOut
        case .rise:        return .easeOut
        case .slide:       return .easeOut
        case .scalePop:    return .easeOut
        case .springIn:    return .spring
        case .elasticIn:   return .elastic
        case .typewriter:  return .linear
        case .blurIn:      return .easeOut
        case .rotateIn:    return .back
        case .maskReveal:  return .easeOut
        case .counterRoll: return .easeOut
        }
    }
}

/// The unit each animation staggers over.
public enum Granularity: String, CaseIterable, Codable, Sendable, Identifiable {
    case character
    case word
    case line

    public var id: String { rawValue }
    public var labelKey: String { "granularity.\(rawValue)" }
}

/// The direction a slide/rise travels from.
public enum SlideDirection: String, CaseIterable, Codable, Sendable, Identifiable {
    case up, down, left, right

    public var id: String { rawValue }
    public var labelKey: String { "direction.\(rawValue)" }

    /// Unit offset (in the "before" state) as a fraction of `distance`.
    public var unitOffset: (dx: Double, dy: Double) {
        switch self {
        case .up:    return (0,  1)   // starts below, rises up
        case .down:  return (0, -1)
        case .left:  return (1,  0)   // starts to the right, slides left
        case .right: return (-1, 0)
        }
    }
}

/// A fully-parameterized kinetic animation preset. Codable so Jac can save/load
/// his own library to Application Support.
///
/// Decoding is hand-written (`init(from:)`) so presets saved by earlier versions
/// — which lack the exit-animation keys — still load, defaulting the new fields
/// rather than failing the whole file. Never break an existing preset library.
public struct AnimationPreset: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var name: String
    public var kind: AnimationKind
    public var granularity: Granularity
    public var easing: Easing
    public var spring: SpringParameters
    /// Control points for the `.custom` easing curve.
    public var bezier: BezierParameters

    /// Duration (seconds) of a single element's animation.
    public var elementDuration: Double
    /// Delay (seconds) added per element index — the stagger.
    public var stagger: Double
    /// Direction for slide/rise kinds.
    public var direction: SlideDirection
    /// Travel distance in points for slide/rise (also the elastic throw).
    public var distance: Double
    /// Starting scale for scale/spring kinds (1 = no scale change).
    public var startScale: Double
    /// Starting rotation in degrees for rotateIn.
    public var startRotation: Double
    /// Starting blur radius in points for blurIn.
    public var startBlur: Double

    // MARK: Exit (out) animation
    //
    // The clip plays entrance → hold → exit. When `exitEnabled` is false the
    // title just holds on the last frame (the original behavior). The exit is a
    // time-reversed entrance of `exitKind`, so it reuses the same spatial
    // parameters (direction/distance/scale/…) with its own easing and timing.

    /// Whether the title animates back off after the hold.
    public var exitEnabled: Bool
    /// The animation family used for the exit (independent of the entrance).
    public var exitKind: AnimationKind
    /// Easing for the exit phase.
    public var exitEasing: Easing
    /// Duration (seconds) of a single element's exit.
    public var exitDuration: Double
    /// Per-element delay for the exit stagger.
    public var exitStagger: Double

    public init(id: UUID = UUID(),
                name: String,
                kind: AnimationKind,
                granularity: Granularity = .character,
                easing: Easing? = nil,
                spring: SpringParameters = .default,
                bezier: BezierParameters = .easeInOut,
                elementDuration: Double = 0.6,
                stagger: Double = 0.04,
                direction: SlideDirection = .up,
                distance: Double = 60,
                startScale: Double = 0.2,
                startRotation: Double = -25,
                startBlur: Double = 14,
                exitEnabled: Bool = false,
                exitKind: AnimationKind = .fade,
                exitEasing: Easing = .easeIn,
                exitDuration: Double = 0.5,
                exitStagger: Double = 0.03) {
        self.id = id
        self.name = name
        self.kind = kind
        self.granularity = granularity
        self.easing = easing ?? kind.defaultEasing
        self.spring = spring
        self.bezier = bezier
        self.elementDuration = elementDuration
        self.stagger = stagger
        self.direction = direction
        self.distance = distance
        self.startScale = startScale
        self.startRotation = startRotation
        self.startBlur = startBlur
        self.exitEnabled = exitEnabled
        self.exitKind = exitKind
        self.exitEasing = exitEasing
        self.exitDuration = exitDuration
        self.exitStagger = exitStagger
    }

    // MARK: Durable Codable

    private enum CodingKeys: String, CodingKey {
        case id, name, kind, granularity, easing, spring, bezier
        case elementDuration, stagger, direction, distance
        case startScale, startRotation, startBlur
        case exitEnabled, exitKind, exitEasing, exitDuration, exitStagger
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decode(String.self, forKey: .name)
        kind = try c.decode(AnimationKind.self, forKey: .kind)
        granularity = try c.decodeIfPresent(Granularity.self, forKey: .granularity) ?? .character
        easing = try c.decodeIfPresent(Easing.self, forKey: .easing) ?? kind.defaultEasing
        spring = try c.decodeIfPresent(SpringParameters.self, forKey: .spring) ?? .default
        bezier = try c.decodeIfPresent(BezierParameters.self, forKey: .bezier) ?? .easeInOut
        elementDuration = try c.decodeIfPresent(Double.self, forKey: .elementDuration) ?? 0.6
        stagger = try c.decodeIfPresent(Double.self, forKey: .stagger) ?? 0.04
        direction = try c.decodeIfPresent(SlideDirection.self, forKey: .direction) ?? .up
        distance = try c.decodeIfPresent(Double.self, forKey: .distance) ?? 60
        startScale = try c.decodeIfPresent(Double.self, forKey: .startScale) ?? 0.2
        startRotation = try c.decodeIfPresent(Double.self, forKey: .startRotation) ?? -25
        startBlur = try c.decodeIfPresent(Double.self, forKey: .startBlur) ?? 14
        // New in the exit-animation release — default gracefully for old files.
        exitEnabled = try c.decodeIfPresent(Bool.self, forKey: .exitEnabled) ?? false
        exitKind = try c.decodeIfPresent(AnimationKind.self, forKey: .exitKind) ?? .fade
        exitEasing = try c.decodeIfPresent(Easing.self, forKey: .exitEasing) ?? .easeIn
        exitDuration = try c.decodeIfPresent(Double.self, forKey: .exitDuration) ?? 0.5
        exitStagger = try c.decodeIfPresent(Double.self, forKey: .exitStagger) ?? 0.03
    }

    /// The total time from the first element starting to the last element
    /// finishing, given `count` elements.
    public func totalDuration(elementCount count: Int) -> Double {
        guard count > 0 else { return elementDuration }
        return elementDuration + stagger * Double(count - 1)
    }

    /// Total exit time across all elements, or 0 when the exit is disabled.
    public func exitTotalDuration(elementCount count: Int) -> Double {
        guard exitEnabled else { return 0 }
        guard count > 0 else { return exitDuration }
        return exitDuration + exitStagger * Double(count - 1)
    }

    // MARK: - Built-in library

    public static var builtIns: [AnimationPreset] {
        [
            AnimationPreset(name: "Fondu", kind: .fade, granularity: .word,
                            elementDuration: 0.7, stagger: 0.06),
            AnimationPreset(name: "Montée", kind: .rise, granularity: .character,
                            elementDuration: 0.55, stagger: 0.035, distance: 55),
            AnimationPreset(name: "Glissé", kind: .slide, granularity: .word,
                            elementDuration: 0.6, stagger: 0.05,
                            direction: .left, distance: 120),
            AnimationPreset(name: "Pop", kind: .scalePop, granularity: .character,
                            elementDuration: 0.5, stagger: 0.03, startScale: 0.0),
            AnimationPreset(name: "Ressort", kind: .springIn, granularity: .character,
                            spring: SpringParameters(damping: 0.42, response: 9),
                            elementDuration: 0.8, stagger: 0.04, startScale: 0.0),
            AnimationPreset(name: "Élastique", kind: .elasticIn, granularity: .word,
                            elementDuration: 0.9, stagger: 0.06, distance: 40),
            AnimationPreset(name: "Machine à écrire", kind: .typewriter, granularity: .character,
                            elementDuration: 0.02, stagger: 0.06),
            AnimationPreset(name: "Flou", kind: .blurIn, granularity: .word,
                            elementDuration: 0.7, stagger: 0.06, startBlur: 18),
            AnimationPreset(name: "Rotation", kind: .rotateIn, granularity: .character,
                            elementDuration: 0.65, stagger: 0.04, startRotation: -35),
            AnimationPreset(name: "Révélation", kind: .maskReveal, granularity: .word,
                            elementDuration: 0.75, stagger: 0.06),
            AnimationPreset(name: "Compteur", kind: .counterRoll, granularity: .character,
                            elementDuration: 1.0, stagger: 0.05),
        ]
    }
}
