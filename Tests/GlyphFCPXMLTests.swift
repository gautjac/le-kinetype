import XCTest
import Foundation
@testable import LeKinetype

/// The per-glyph FCPXML exporter: one connected title per rig element with its
/// own keyframes, positioned at the glyph's home.
final class GlyphFCPXMLTests: XCTestCase {

    private func doc(text: String, kind: AnimationKind = .fade,
                    granularity: Granularity = .character) -> KinetypeDocument {
        var d = KinetypeDocument()
        d.text = text
        d.canvasWidth = 400; d.canvasHeight = 200
        d.style.fontSize = 60
        d.preset = AnimationPreset(name: "T", kind: kind, granularity: granularity,
                                   easing: .linear, elementDuration: 0.4, stagger: 0.05)
        d.holdSeconds = 0.3
        return d
    }

    func testOneTitlePerElement() {
        let d = doc(text: "ABC")
        let xml = GlyphFCPXMLExporter(document: d).xmlString()
        let count = xml.components(separatedBy: "<title ").count - 1
        XCTAssertEqual(count, d.elementCount)           // 3 glyphs → 3 titles
        XCTAssertEqual(count, 3)
    }

    func testTitlesAreConnectedOnStackedLanes() {
        let xml = GlyphFCPXMLExporter(document: doc(text: "AB")).xmlString()
        XCTAssertTrue(xml.contains("lane=\"1\""))
        XCTAssertTrue(xml.contains("lane=\"2\""))
        XCTAssertTrue(xml.contains("<gap "))
        XCTAssertTrue(xml.contains("ref=\"r2\""))       // Basic Title effect
    }

    func testCenteredGlyphSitsAtOrigin() {
        // A centered single glyph maps to FCP position (0,0); a fade preset never
        // moves it, so every Position keyframe is exactly "0.000 0.000".
        let xml = GlyphFCPXMLExporter(document: doc(text: "A")).xmlString()
        XCTAssertTrue(xml.contains("<param name=\"position\""))
        XCTAssertTrue(xml.contains("value=\"0.000 0.000\""),
                      "centered glyph should be at the canvas center in FCP space")
    }

    func testUsesStandardClipTransformAndBlend() {
        // Transform via adjust-transform and opacity via adjust-blend — the
        // reliable, keyframable clip-level intrinsics (not Basic Title's
        // internal published params, which FCP silently drops).
        let xml = GlyphFCPXMLExporter(document: doc(text: "A")).xmlString()
        XCTAssertTrue(xml.contains("<adjust-transform>"))
        XCTAssertTrue(xml.contains("<param name=\"scale\""))
        XCTAssertTrue(xml.contains("<param name=\"rotation\""))
        XCTAssertTrue(xml.contains("<adjust-blend"))
        XCTAssertTrue(xml.contains("<param name=\"amount\""))
    }

    func testMovingGlyphHasKeyframes() {
        // A rise glyph moves, so its position param carries more than the two
        // endpoint keyframes a static glyph would collapse to.
        var d = doc(text: "A", kind: .rise)
        d.preset.direction = .up
        d.preset.distance = 80
        let xml = GlyphFCPXMLExporter(document: d).xmlString()
        guard let s = xml.range(of: "<param name=\"position\""),
              let e = xml.range(of: "</param>", range: s.upperBound..<xml.endIndex) else {
            return XCTFail("no position param")
        }
        let kf = xml[s.upperBound..<e.lowerBound].components(separatedBy: "<keyframe ").count - 1
        XCTAssertGreaterThan(kf, 2, "a moving glyph should keyframe its path")
    }

    func testScaleIsEmittedAsFraction() {
        // adjust-transform scale is a fraction: a settled scale-pop glyph reaches
        // ~1.0 (100%), not 100.
        var d = doc(text: "A", kind: .scalePop)
        d.preset.startScale = 0
        let xml = GlyphFCPXMLExporter(document: d).xmlString()
        guard let s = xml.range(of: "<param name=\"scale\""),
              let e = xml.range(of: "</param>", range: s.upperBound..<xml.endIndex) else {
            return XCTFail("no scale param")
        }
        let block = String(xml[s.upperBound..<e.lowerBound])
        XCTAssertTrue(block.contains("1.000 1.000"),
                      "settled scale should be 1.0 (100%) in adjust-transform units")
    }

    func testKeyframesOmitInterpAttribute() {
        // Spatial params (position/rotation) drop the whole animation if a
        // keyframe carries an `interp` attribute — so we must not emit one.
        let xml = GlyphFCPXMLExporter(document: doc(text: "AB", kind: .rise)).xmlString()
        XCTAssertTrue(xml.contains("<keyframe "))
        XCTAssertFalse(xml.contains("interp="), "keyframes must not carry interp")
    }

    func testEscapesText() {
        let xml = GlyphFCPXMLExporter(document: doc(text: "<&>")).xmlString()
        XCTAssertTrue(xml.contains("&lt;") || xml.contains("&amp;") || xml.contains("&gt;"))
        XCTAssertFalse(xml.contains("<text-style ref=\"ts0\"><"))  // raw '<' not leaked
    }

    func testWellFormedXML() throws {
        let xml = GlyphFCPXMLExporter(document: doc(text: "Bonjour")).xmlString()
        XCTAssertNoThrow(try XMLDocument(data: Data(xml.utf8), options: []))
    }

    func testConstantRunsAreDeduped() {
        // A fade glyph never moves or scales, so Position/Scale collapse to two
        // keyframes (endpoints) rather than one per frame.
        let d = doc(text: "A")   // ~21 frames of clip
        let xml = GlyphFCPXMLExporter(document: d).xmlString()
        guard let posStart = xml.range(of: "<param name=\"position\""),
              let posEnd = xml.range(of: "</param>", range: posStart.upperBound..<xml.endIndex) else {
            return XCTFail("no position param")
        }
        let block = xml[posStart.upperBound..<posEnd.lowerBound]
        let kf = block.components(separatedBy: "<keyframe ").count - 1
        XCTAssertEqual(kf, 2, "a non-moving param should dedupe to two keyframes")
    }
}
