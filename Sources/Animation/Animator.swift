import Foundation
import CoreGraphics

/// The resolved visual state of one element at one instant.
public struct ElementState: Sendable, Equatable {
    public var opacity: Double
    /// Offset from the element's laid-out home position, in points.
    public var offset: CGSize
    public var scale: Double
    /// Rotation in degrees (about the element center).
    public var rotation: Double
    /// Blur radius in points.
    public var blur: Double

    /// Clip the element to its laid-out line box (used by mask-reveal so glyphs
    /// emerge from behind a fixed edge, and by the counter roll).
    public var clipsToLineBox: Bool = false
    /// Render this element as a rolling numeric odometer (counter roll).
    public var odometer: Bool = false
    /// The raw eased reveal (0 = hidden, 1 = home) — read by the mask/odometer
    /// renderers, which drive their own geometry from it.
    public var reveal: Double = 1

    public static let identity = ElementState(opacity: 1, offset: .zero,
                                              scale: 1, rotation: 0, blur: 0)
}

/// Computes element states over time from an `AnimationPreset`. Pure math — no
/// UIKit/AppKit — so it is identical across preview and every export path.
///
/// The clip is three phases: **entrance** (staggered in) → **hold** (settled on
/// the last frame for `holdSeconds`) → **exit** (staggered out, when enabled).
/// The exit is a time-reversed entrance of `preset.exitKind`, reusing the same
/// spatial parameters. `elementCount` and `holdSeconds` are needed to know when
/// the exit begins; both default so callers that only care about entrance timing
/// (e.g. unit tests) can construct an `Animator` from a preset alone.
public struct Animator: Sendable {
    public let preset: AnimationPreset
    public let elementCount: Int
    public let holdSeconds: Double

    public init(preset: AnimationPreset, elementCount: Int = 0, holdSeconds: Double = 0) {
        self.preset = preset
        self.elementCount = elementCount
        self.holdSeconds = max(holdSeconds, 0)
    }

    /// Global time at which the entrance has fully settled (last element done).
    public var entranceEnd: Double {
        preset.totalDuration(elementCount: elementCount)
    }

    /// Global time at which the exit begins (after the hold).
    public var exitStart: Double {
        entranceEnd + holdSeconds
    }

    /// The local progress `p ∈ [0, 1]` for element `index` at global time `t`,
    /// accounting for the per-element stagger. Returns 0 before the element
    /// starts and 1 after it finishes (unclamped eased overshoot happens inside
    /// `state(...)`).
    public func localProgress(index: Int, time t: Double) -> Double {
        let start = Double(index) * preset.stagger
        let dur = max(preset.elementDuration, 0.0001)
        return min(max((t - start) / dur, 0), 1)
    }

    /// Local exit progress `∈ [0, 1]` for element `index` — 0 at `exitStart`,
    /// 1 when that element has fully left.
    public func exitProgress(index: Int, time t: Double) -> Double {
        let start = Double(index) * preset.exitStagger
        let dur = max(preset.exitDuration, 0.0001)
        return min(max((t - exitStart - start) / dur, 0), 1)
    }

    /// The eased state of one element at global time `t`.
    public func state(index: Int, time t: Double) -> ElementState {
        if preset.exitEnabled && t >= exitStart {
            // Exit: play the exit kind's entrance in reverse. At exit-progress 0
            // the element is fully shown (e = 1); at 1 it is fully hidden (e = 0).
            let xp = exitProgress(index: index, time: t)
            let eased = preset.exitEasing.value(at: xp, spring: preset.spring,
                                                bezier: preset.bezier)
            return makeState(kind: preset.exitKind, e: 1 - eased, p: 1 - xp)
        } else {
            let p = localProgress(index: index, time: t)
            let e = preset.easing.value(at: p, spring: preset.spring, bezier: preset.bezier)
            return makeState(kind: preset.kind, e: e, p: p)
        }
    }

    // MARK: - Shared state builder

    /// Build an `ElementState` for `kind` given an eased value `e` (0 = hidden,
    /// 1 = home; may overshoot) and the raw progress `p` (used by kinds whose
    /// opacity should track wall-clock, like the spring/typewriter families).
    /// Spatial parameters come from `preset`, so entrance and exit share them.
    private func makeState(kind: AnimationKind, e: Double, p: Double) -> ElementState {
        switch kind {
        case .fade:
            return ElementState(opacity: p <= 0 ? 0 : e,
                                offset: .zero, scale: 1, rotation: 0, blur: 0)

        case .rise:
            let (dx, dy) = preset.direction.unitOffset
            let travel = 1 - e
            return ElementState(opacity: min(e * 1.4, 1),
                                offset: CGSize(width: dx * preset.distance * travel,
                                               height: -dy * preset.distance * travel),
                                scale: 1, rotation: 0, blur: 0)

        case .slide:
            let (dx, dy) = preset.direction.unitOffset
            let travel = 1 - e
            return ElementState(opacity: min(e * 1.6, 1),
                                offset: CGSize(width: dx * preset.distance * travel,
                                               height: -dy * preset.distance * travel),
                                scale: 1, rotation: 0, blur: 0)

        case .scalePop:
            let s = preset.startScale + (1 - preset.startScale) * e
            return ElementState(opacity: min(e * 1.5, 1), offset: .zero,
                                scale: s, rotation: 0, blur: 0)

        case .springIn:
            // Spring easing already overshoots; drive scale with it directly.
            let s = preset.startScale + (1 - preset.startScale) * e
            return ElementState(opacity: min(p * 3, 1), offset: .zero,
                                scale: s, rotation: 0, blur: 0)

        case .elasticIn:
            let (dx, dy) = preset.direction.unitOffset
            let travel = 1 - e   // elastic e overshoots past 1 → negative travel = overshoot
            return ElementState(opacity: min(p * 3, 1),
                                offset: CGSize(width: dx * preset.distance * travel,
                                               height: -dy * preset.distance * travel),
                                scale: 1, rotation: 0, blur: 0)

        case .typewriter:
            // Hard step: element is invisible until its start, then fully on.
            return ElementState(opacity: p > 0 ? 1 : 0, offset: .zero,
                                scale: 1, rotation: 0, blur: 0)

        case .blurIn:
            let blur = preset.startBlur * (1 - e)
            return ElementState(opacity: min(e * 1.4, 1), offset: .zero,
                                scale: 1, rotation: 0, blur: blur)

        case .rotateIn:
            let rot = preset.startRotation * (1 - e)
            return ElementState(opacity: min(e * 1.5, 1), offset: .zero,
                                scale: 1, rotation: rot, blur: 0)

        case .maskReveal:
            // Glyphs rise from behind their line box. The renderer computes the
            // rise from the frame height (guaranteeing a full hide) and clips to
            // the box; here we just carry the reveal and the clip flag.
            return ElementState(opacity: min(e * 2, 1), offset: .zero,
                                scale: 1, rotation: 0, blur: 0,
                                clipsToLineBox: true, reveal: e)

        case .counterRoll:
            // Numeric odometer: the renderer rolls each digit toward its target
            // using `reveal`. Non-digit characters just fade.
            return ElementState(opacity: min(e * 4, 1), offset: .zero,
                                scale: 1, rotation: 0, blur: 0,
                                clipsToLineBox: true, odometer: true, reveal: e)
        }
    }
}
