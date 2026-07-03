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

    public var id: String { rawValue }

    public var labelKey: String { "preset.\(rawValue)" }

    /// A default easing that flatters this kind, used when a preset is created.
    public var defaultEasing: Easing {
        switch self {
        case .fade:       return .easeInOut
        case .rise:       return .easeOut
        case .slide:      return .easeOut
        case .scalePop:   return .easeOut
        case .springIn:   return .spring
        case .elasticIn:  return .elastic
        case .typewriter: return .linear
        case .blurIn:     return .easeOut
        case .rotateIn:   return .back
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
public struct AnimationPreset: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var name: String
    public var kind: AnimationKind
    public var granularity: Granularity
    public var easing: Easing
    public var spring: SpringParameters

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

    public init(id: UUID = UUID(),
                name: String,
                kind: AnimationKind,
                granularity: Granularity = .character,
                easing: Easing? = nil,
                spring: SpringParameters = .default,
                elementDuration: Double = 0.6,
                stagger: Double = 0.04,
                direction: SlideDirection = .up,
                distance: Double = 60,
                startScale: Double = 0.2,
                startRotation: Double = -25,
                startBlur: Double = 14) {
        self.id = id
        self.name = name
        self.kind = kind
        self.granularity = granularity
        self.easing = easing ?? kind.defaultEasing
        self.spring = spring
        self.elementDuration = elementDuration
        self.stagger = stagger
        self.direction = direction
        self.distance = distance
        self.startScale = startScale
        self.startRotation = startRotation
        self.startBlur = startBlur
    }

    /// The total time from the first element starting to the last element
    /// finishing, given `count` elements.
    public func totalDuration(elementCount count: Int) -> Double {
        guard count > 0 else { return elementDuration }
        return elementDuration + stagger * Double(count - 1)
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
        ]
    }
}
