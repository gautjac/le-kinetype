import XCTest
import CoreGraphics
@testable import LeKinetype

/// Exit (out) phase: the clip plays entrance → hold → exit. These lock the
/// timing envelope, the reversal, and that the feature is purely additive
/// (disabled = the original entrance-only behavior).
final class ExitAnimationTests: XCTestCase {

    private func fadePreset(exit: Bool) -> AnimationPreset {
        AnimationPreset(name: "T", kind: .fade, granularity: .character,
                        easing: .linear, elementDuration: 0.5, stagger: 0.1,
                        exitEnabled: exit, exitKind: .fade, exitEasing: .linear,
                        exitDuration: 0.4, exitStagger: 0.05)
    }

    func testClipDurationIncludesExit() {
        var doc = KinetypeDocument()
        doc.holdSeconds = 1.0
        doc.preset = fadePreset(exit: false)
        doc.text = "abc"   // 3 chars
        // entrance = 0.5 + 0.1*2 = 0.7 ; + hold 1.0 = 1.7
        XCTAssertEqual(doc.clipDuration, 1.7, accuracy: 1e-9)

        doc.preset = fadePreset(exit: true)
        // + exit total = 0.4 + 0.05*2 = 0.5  → 2.2
        XCTAssertEqual(doc.clipDuration, 2.2, accuracy: 1e-9)
    }

    func testExitHidesByTheEnd() {
        var doc = KinetypeDocument()
        doc.holdSeconds = 0.5
        doc.preset = fadePreset(exit: true)
        doc.text = "abc"
        let animator = Animator(preset: doc.preset,
                                elementCount: doc.elementCount,
                                holdSeconds: doc.holdSeconds)

        // At the very end every element has fully exited (opacity ~0).
        for i in 0..<doc.elementCount {
            let s = animator.state(index: i, time: doc.clipDuration)
            XCTAssertEqual(s.opacity, 0, accuracy: 1e-6, "element \(i) should be gone")
        }
        // At the exit start the title is still fully shown (identity).
        for i in 0..<doc.elementCount {
            let s = animator.state(index: i, time: animator.exitStart)
            XCTAssertEqual(s.opacity, 1, accuracy: 1e-6, "element \(i) shown at exit start")
        }
    }

    func testExitReversesTravel() {
        // A rise exit should push elements back the way they came (offset grows
        // from zero at exit start to full distance at the end).
        var preset = AnimationPreset(name: "R", kind: .rise, granularity: .character,
                                     easing: .linear, elementDuration: 0.4, stagger: 0.0,
                                     direction: .up, distance: 80,
                                     exitEnabled: true, exitKind: .rise, exitEasing: .linear,
                                     exitDuration: 0.4, exitStagger: 0.0)
        preset.exitKind = .rise
        let animator = Animator(preset: preset, elementCount: 2, holdSeconds: 0.2)

        let atStart = animator.state(index: 0, time: animator.exitStart)
        XCTAssertEqual(atStart.offset.height, 0, accuracy: 1e-6)

        let atEnd = animator.state(index: 0, time: animator.exitStart + preset.exitDuration)
        // Rise up direction → home offset returns toward the "below" start
        // position; the magnitude approaches `distance`.
        XCTAssertEqual(abs(atEnd.offset.height), 80, accuracy: 1e-3)
    }

    func testDisabledExitMatchesEntranceOnly() {
        // With the exit disabled, a late time still resolves to the settled
        // identity state — unchanged from the original behavior.
        let preset = fadePreset(exit: false)
        let animator = Animator(preset: preset, elementCount: 3, holdSeconds: 1)
        let s = animator.state(index: 0, time: 999)
        XCTAssertEqual(s.opacity, 1, accuracy: 1e-9)
    }

    /// Durability: a preset JSON saved before the exit feature (no exit keys)
    /// must still decode, defaulting the exit off — never drop a saved library.
    func testDecodesLegacyPresetWithoutExitKeys() throws {
        let legacy = """
        {
          "id": "5C7E1E2E-0000-0000-0000-000000000000",
          "name": "Vieux",
          "kind": "rise",
          "granularity": "word",
          "easing": "easeOut",
          "spring": { "damping": 0.5, "response": 8 },
          "elementDuration": 0.6,
          "stagger": 0.05,
          "direction": "up",
          "distance": 60,
          "startScale": 0.2,
          "startRotation": -25,
          "startBlur": 14
        }
        """
        let p = try JSONDecoder().decode(AnimationPreset.self, from: Data(legacy.utf8))
        XCTAssertEqual(p.name, "Vieux")
        XCTAssertEqual(p.kind, .rise)
        XCTAssertFalse(p.exitEnabled)
        XCTAssertEqual(p.exitKind, .fade)          // defaulted
        XCTAssertEqual(p.exitDuration, 0.5, accuracy: 1e-9)
    }

    /// A full encode → decode round-trip preserves the exit configuration.
    func testExitRoundTrips() throws {
        let p = fadePreset(exit: true)
        let data = try JSONEncoder().encode(p)
        let back = try JSONDecoder().decode(AnimationPreset.self, from: data)
        XCTAssertEqual(back, p)
    }
}
