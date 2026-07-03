import XCTest
@testable import LeKinetype

final class EasingTests: XCTestCase {

    /// Every non-overshooting curve must anchor at f(0)=0 and f(1)=1 and stay
    /// within [0,1].
    func testBoundaryAnchorsAndRange() {
        let curves: [Easing] = [.linear, .easeIn, .easeOut, .easeInOut]
        for c in curves {
            XCTAssertEqual(c.value(at: 0), 0, accuracy: 1e-9, "\(c) f(0)")
            XCTAssertEqual(c.value(at: 1), 1, accuracy: 1e-9, "\(c) f(1)")
            for i in 0...20 {
                let t = Double(i) / 20
                let v = c.value(at: t)
                XCTAssertGreaterThanOrEqual(v, -1e-9, "\(c) below 0 at \(t)")
                XCTAssertLessThanOrEqual(v, 1 + 1e-9, "\(c) above 1 at \(t)")
            }
        }
    }

    /// Input is clamped to [0,1].
    func testClamping() {
        XCTAssertEqual(Easing.linear.value(at: -5), 0, accuracy: 1e-9)
        XCTAssertEqual(Easing.linear.value(at: 5), 1, accuracy: 1e-9)
        XCTAssertEqual(Easing.easeOut.value(at: -0.3), 0, accuracy: 1e-9)
    }

    /// Monotone curves must be non-decreasing.
    func testMonotonicity() {
        let curves: [Easing] = [.linear, .easeIn, .easeOut, .easeInOut]
        for c in curves {
            var prev = -Double.infinity
            for i in 0...100 {
                let v = c.value(at: Double(i) / 100)
                XCTAssertGreaterThanOrEqual(v + 1e-9, prev, "\(c) not monotone")
                prev = v
            }
        }
    }

    /// easeIn starts slow (below linear) and easeOut starts fast (above linear).
    func testEaseShape() {
        let t = 0.25
        XCTAssertLessThan(Easing.easeIn.value(at: t), t, "easeIn should lag early")
        XCTAssertGreaterThan(Easing.easeOut.value(at: t), t, "easeOut should lead early")
    }

    /// Overshooting curves are allowed to exceed 1 somewhere but must land at 1.
    func testOvershootCurvesLand() {
        for c in [Easing.elastic, .back] {
            XCTAssertEqual(c.value(at: 0), 0, accuracy: 1e-6, "\(c) f(0)")
            XCTAssertEqual(c.value(at: 1), 1, accuracy: 1e-6, "\(c) f(1)")
        }
        // back overshoots above 1 near the end.
        let maxBack = stride(from: 0.0, through: 1.0, by: 0.01)
            .map { Easing.back.value(at: $0) }.max()!
        XCTAssertGreaterThan(maxBack, 1.0, "back should overshoot")
        XCTAssertTrue(Easing.back.canOvershoot)
        XCTAssertFalse(Easing.linear.canOvershoot)
    }

    /// Spring settles: at t=1 it returns ~1 for a reasonable damping, and a
    /// bouncier (lower-damping) spring overshoots somewhere in the middle.
    func testSpring() {
        let bouncy = SpringParameters(damping: 0.3, response: 9)
        XCTAssertEqual(Easing.spring.value(at: 0, spring: bouncy), 0, accuracy: 1e-9)
        XCTAssertEqual(Easing.spring.value(at: 1, spring: bouncy), 1, accuracy: 1e-9)
        let peak = stride(from: 0.0, through: 1.0, by: 0.01)
            .map { Easing.spring.value(at: $0, spring: bouncy) }.max()!
        XCTAssertGreaterThan(peak, 1.0, "a bouncy spring should overshoot")

        // Critically damped (ζ = 1) must not overshoot.
        let crit = SpringParameters(damping: 1.0, response: 8)
        let critPeak = stride(from: 0.0, through: 1.0, by: 0.01)
            .map { Easing.spring.value(at: $0, spring: crit) }.max()!
        XCTAssertLessThanOrEqual(critPeak, 1.0 + 1e-6, "critically damped shouldn't overshoot")
    }
}
