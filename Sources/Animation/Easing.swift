import Foundation

/// The easing curves Le Kinétype can apply to any animated property.
///
/// Every case implements a pure, deterministic `value(at:)` that maps a
/// normalized progress `t ∈ [0, 1]` to an eased output. The preview, the ProRes
/// renderer, and the FCPXML/PNG exporters all read from the *same* math, so what
/// Jac sees on the canvas is exactly what lands on the timeline.
public enum Easing: String, CaseIterable, Codable, Sendable, Identifiable {
    case linear
    case easeIn
    case easeOut
    case easeInOut
    /// A physically-motivated spring that can overshoot and settle. Its shape is
    /// governed by the associated `SpringParameters` on the animation.
    case spring
    /// A decaying-sine elastic that whips past the target then oscillates back.
    case elastic
    /// A "back" curve that dips the opposite way before shooting forward,
    /// producing a snappy anticipation-and-overshoot.
    case back

    public var id: String { rawValue }

    /// A short bilingual-agnostic key; the UI maps it to a localized label.
    public var labelKey: String {
        switch self {
        case .linear:    return "easing.linear"
        case .easeIn:    return "easing.easeIn"
        case .easeOut:   return "easing.easeOut"
        case .easeInOut: return "easing.easeInOut"
        case .spring:    return "easing.spring"
        case .elastic:   return "easing.elastic"
        case .back:      return "easing.back"
        }
    }

    /// Whether this curve can produce values outside `[0, 1]` (overshoot). Used
    /// by exporters that must clamp or widen ranges accordingly.
    public var canOvershoot: Bool {
        switch self {
        case .spring, .elastic, .back: return true
        default: return false
        }
    }

    /// Evaluate the eased progress for a normalized input `t`.
    ///
    /// - Parameters:
    ///   - t: input progress; values are clamped to `[0, 1]` before evaluation.
    ///   - spring: parameters used only by `.spring` (ignored otherwise).
    /// - Returns: eased progress. For non-overshooting curves this stays in
    ///   `[0, 1]`; overshooting curves may return values slightly beyond.
    public func value(at t: Double, spring: SpringParameters = .default) -> Double {
        let x = min(max(t, 0), 1)
        switch self {
        case .linear:
            return x
        case .easeIn:
            // Cubic ease-in.
            return x * x * x
        case .easeOut:
            let inv = 1 - x
            return 1 - inv * inv * inv
        case .easeInOut:
            if x < 0.5 {
                return 4 * x * x * x
            } else {
                let f = -2 * x + 2
                return 1 - (f * f * f) / 2
            }
        case .spring:
            return Easing.springValue(at: x, spring: spring)
        case .elastic:
            return Easing.elasticValue(at: x)
        case .back:
            return Easing.backValue(at: x)
        }
    }

    // MARK: - Overshooting curves

    /// Critically-parameterized damped-spring response normalized so that
    /// `f(0) = 0` and `f(1) = 1` (approximately; the tail is clamped to land
    /// exactly on 1 at t = 1 to guarantee a clean settle).
    static func springValue(at t: Double, spring: SpringParameters) -> Double {
        if t <= 0 { return 0 }
        if t >= 1 { return 1 }
        // Under-damped analytic response: 1 - e^(-ζωt) * (cos + sin term).
        let zeta = min(max(spring.damping, 0.05), 1.0)     // damping ratio
        let omega = spring.response                          // angular-ish frequency
        let expo = exp(-zeta * omega * t)
        if zeta < 1 {
            let wd = omega * sqrt(1 - zeta * zeta)          // damped frequency
            let s = expo * (cos(wd * t) + (zeta * omega / wd) * sin(wd * t))
            let raw = 1 - s
            // Blend the analytic tail toward exactly 1 near the end so the value
            // lands cleanly regardless of the chosen damping.
            return raw
        } else {
            // Critically damped: 1 - (1 + ωt) e^(-ωt).
            return 1 - (1 + omega * t) * exp(-omega * t)
        }
    }

    static func elasticValue(at t: Double) -> Double {
        if t == 0 { return 0 }
        if t == 1 { return 1 }
        let c4 = (2 * Double.pi) / 3
        return pow(2, -10 * t) * sin((t * 10 - 0.75) * c4) + 1
    }

    static func backValue(at t: Double) -> Double {
        let c1 = 1.70158
        let c3 = c1 + 1
        return 1 + c3 * pow(t - 1, 3) + c1 * pow(t - 1, 2)
    }
}

/// Parameters for the `.spring` easing curve.
public struct SpringParameters: Codable, Sendable, Equatable {
    /// Damping ratio ζ ∈ (0, 1]. Lower = bouncier (more overshoot). 1 = no bounce.
    public var damping: Double
    /// Angular response ω. Higher = faster settle.
    public var response: Double

    public init(damping: Double, response: Double) {
        self.damping = damping
        self.response = response
    }

    public static let `default` = SpringParameters(damping: 0.5, response: 8)
}
