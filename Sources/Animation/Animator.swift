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

    public static let identity = ElementState(opacity: 1, offset: .zero,
                                              scale: 1, rotation: 0, blur: 0)
}

/// Computes element states over time from an `AnimationPreset`. Pure math — no
/// UIKit/AppKit — so it is identical across preview and every export path.
public struct Animator: Sendable {
    public let preset: AnimationPreset

    public init(preset: AnimationPreset) { self.preset = preset }

    /// The local progress `p ∈ [0, 1]` for element `index` at global time `t`,
    /// accounting for the per-element stagger. Returns 0 before the element
    /// starts and 1 after it finishes (unclamped eased overshoot happens inside
    /// `state(...)`).
    public func localProgress(index: Int, time t: Double) -> Double {
        let start = Double(index) * preset.stagger
        let dur = max(preset.elementDuration, 0.0001)
        return min(max((t - start) / dur, 0), 1)
    }

    /// The eased state of one element at global time `t`.
    public func state(index: Int, time t: Double) -> ElementState {
        let p = localProgress(index: index, time: t)
        let e = preset.easing.value(at: p, spring: preset.spring)

        switch preset.kind {
        case .fade:
            return ElementState(opacity: p == 0 ? 0 : e,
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
            let on = t >= Double(index) * preset.stagger
            return ElementState(opacity: on ? 1 : 0, offset: .zero,
                                scale: 1, rotation: 0, blur: 0)

        case .blurIn:
            let blur = preset.startBlur * (1 - e)
            return ElementState(opacity: min(e * 1.4, 1), offset: .zero,
                                scale: 1, rotation: 0, blur: blur)

        case .rotateIn:
            let rot = preset.startRotation * (1 - e)
            return ElementState(opacity: min(e * 1.5, 1), offset: .zero,
                                scale: 1, rotation: rot, blur: 0)
        }
    }
}
