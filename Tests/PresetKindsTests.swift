import XCTest
import CoreGraphics
@testable import LeKinetype

/// The two new kinds: mask-reveal (clip + rise) and counter-roll (odometer).
final class PresetKindsTests: XCTestCase {

    func testMaskRevealCarriesClipAndReveal() {
        let preset = AnimationPreset(name: "M", kind: .maskReveal, granularity: .character,
                                     easing: .linear, elementDuration: 1.0, stagger: 0.0)
        let a = Animator(preset: preset, elementCount: 1, holdSeconds: 0)
        let mid = a.state(index: 0, time: 0.5)
        XCTAssertTrue(mid.clipsToLineBox)
        XCTAssertFalse(mid.odometer)
        XCTAssertEqual(mid.reveal, 0.5, accuracy: 1e-9)   // linear easing
        // Hidden at the start, home by the end.
        XCTAssertEqual(a.state(index: 0, time: 0).reveal, 0, accuracy: 1e-9)
        XCTAssertEqual(a.state(index: 0, time: 1.0).reveal, 1, accuracy: 1e-9)
    }

    func testCounterRollFlagsOdometer() {
        let preset = AnimationPreset(name: "C", kind: .counterRoll, granularity: .character,
                                     easing: .linear, elementDuration: 1.0, stagger: 0.0)
        let a = Animator(preset: preset, elementCount: 1, holdSeconds: 0)
        let s = a.state(index: 0, time: 0.5)
        XCTAssertTrue(s.odometer)
        XCTAssertTrue(s.clipsToLineBox)
    }

    func testSingleDigitHelper() {
        XCTAssertEqual(FrameRenderer.singleDigit("5"), 5)
        XCTAssertEqual(FrameRenderer.singleDigit("0"), 0)
        XCTAssertNil(FrameRenderer.singleDigit("a"))
        XCTAssertNil(FrameRenderer.singleDigit("12"))
        XCTAssertNil(FrameRenderer.singleDigit(""))
    }

    func testBuiltInsIncludeNewKinds() {
        let kinds = AnimationPreset.builtIns.map(\.kind)
        XCTAssertTrue(kinds.contains(.maskReveal))
        XCTAssertTrue(kinds.contains(.counterRoll))
    }

    func testRendersMaskRevealFrame() {
        var doc = KinetypeDocument()
        doc.text = "TITRE"
        doc.canvasWidth = 600; doc.canvasHeight = 300
        doc.preset = AnimationPreset(name: "M", kind: .maskReveal, granularity: .word,
                                     elementDuration: 0.7, stagger: 0.05)
        let r = FrameRenderer(document: doc)
        XCTAssertNotNil(r.makeBitmap(time: doc.clipDuration * 0.5, pixelScale: 1,
                                     transparent: true)?.makeImage())
    }

    func testRendersCounterRollFrame() {
        var doc = KinetypeDocument()
        doc.text = "2024"
        doc.canvasWidth = 600; doc.canvasHeight = 300
        doc.preset = AnimationPreset(name: "C", kind: .counterRoll, granularity: .character,
                                     elementDuration: 1.0, stagger: 0.05)
        let r = FrameRenderer(document: doc)
        // Mid-roll and at the end both rasterize.
        XCTAssertNotNil(r.makeBitmap(time: 0.4, pixelScale: 1, transparent: true)?.makeImage())
        XCTAssertNotNil(r.makeBitmap(time: doc.clipDuration, pixelScale: 1,
                                     transparent: true)?.makeImage())
    }
}
