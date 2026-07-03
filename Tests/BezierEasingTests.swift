import XCTest
@testable import LeKinetype

/// The custom cubic-bezier easing: boundary anchors, monotonic timing curves,
/// overshoot, and durable decoding of the new preset field.
final class BezierEasingTests: XCTestCase {

    func testAnchorsAtEndpoints() {
        let curves = [BezierParameters.linear, .easeInOut,
                      BezierParameters(x1: 0.25, y1: 0.1, x2: 0.25, y2: 1),
                      BezierParameters(x1: 0.34, y1: 1.56, x2: 0.64, y2: 1)]
        for b in curves {
            XCTAssertEqual(b.y(forX: 0), 0, accuracy: 1e-4)
            XCTAssertEqual(b.y(forX: 1), 1, accuracy: 1e-4)
        }
    }

    func testLinearIsIdentity() {
        for i in 0...10 {
            let x = Double(i) / 10
            XCTAssertEqual(BezierParameters.linear.y(forX: x), x, accuracy: 1e-3)
        }
    }

    func testMonotonicTimingCurveIsNonDecreasing() {
        // Control points inside the unit square → monotone output.
        let b = BezierParameters(x1: 0.42, y1: 0, x2: 0.58, y2: 1)
        var prev = -Double.infinity
        for i in 0...100 {
            let y = b.y(forX: Double(i) / 100)
            XCTAssertGreaterThanOrEqual(y + 1e-6, prev)
            prev = y
        }
    }

    func testOvershootExceedsOne() {
        let back = BezierParameters(x1: 0.34, y1: 1.56, x2: 0.64, y2: 1)
        let peak = stride(from: 0.0, through: 1.0, by: 0.01).map { back.y(forX: $0) }.max()!
        XCTAssertGreaterThan(peak, 1.0)
    }

    func testEasingCustomUsesBezier() {
        let b = BezierParameters(x1: 0.42, y1: 0, x2: 0.58, y2: 1)
        XCTAssertEqual(Easing.custom.value(at: 0.5, bezier: b), b.y(forX: 0.5), accuracy: 1e-9)
        XCTAssertTrue(Easing.custom.canOvershoot)
    }

    func testPresetDecodesWithoutBezierKey() throws {
        let legacy = """
        { "name": "X", "kind": "fade", "granularity": "word", "easing": "linear",
          "spring": {"damping":0.5,"response":8}, "elementDuration": 0.6,
          "stagger": 0.04, "direction": "up", "distance": 60,
          "startScale": 0.2, "startRotation": -25, "startBlur": 14 }
        """
        let p = try JSONDecoder().decode(AnimationPreset.self, from: Data(legacy.utf8))
        XCTAssertEqual(p.bezier, .easeInOut)   // defaulted
    }

    func testCustomEasingPresetRoundTrips() throws {
        var p = AnimationPreset(name: "C", kind: .rise, easing: .custom)
        p.bezier = BezierParameters(x1: 0.1, y1: 0.9, x2: 0.3, y2: 1.2)
        let back = try JSONDecoder().decode(AnimationPreset.self,
                                            from: JSONEncoder().encode(p))
        XCTAssertEqual(back, p)
    }
}
