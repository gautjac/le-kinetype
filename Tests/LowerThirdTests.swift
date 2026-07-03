import XCTest
import CoreGraphics
@testable import LeKinetype

/// Lower-third mode: the secondary role line joins the rig (continuing the
/// stagger), the stack anchors low, and lower-left placement left-aligns it.
final class LowerThirdTests: XCTestCase {

    private func lowerThirdDoc() -> KinetypeDocument {
        var doc = KinetypeDocument()
        doc.text = "PATRICK NORMAN"
        doc.canvasWidth = 1920
        doc.canvasHeight = 1080
        doc.preset.granularity = .word
        doc.lowerThird.enabled = true
        doc.lowerThird.secondaryText = "Auteur-compositeur"
        doc.lowerThird.placement = .lowerLeft
        doc.lowerThird.marginX = 150
        doc.lowerThird.marginY = 150
        return doc
    }

    func testElementCountIncludesSecondary() {
        let doc = lowerThirdDoc()
        let primary = Rig.elementCount(text: doc.text, granularity: .word)         // 2
        let secondary = Rig.elementCount(text: doc.lowerThird.secondaryText, granularity: .word) // 1
        XCTAssertEqual(doc.elementCount, primary + secondary)
    }

    func testLayoutMergesRunsWithContiguousIndices() {
        let doc = lowerThirdDoc()
        let els = Rig.layout(document: doc)
        XCTAssertEqual(els.count, doc.elementCount)
        // Indices are contiguous 0..<count in stagger order.
        XCTAssertEqual(els.map(\.index).sorted(), Array(0..<els.count))
        // Both runs are present.
        XCTAssertTrue(els.contains { $0.run == .primary })
        XCTAssertTrue(els.contains { $0.run == .secondary })
        // Secondary elements come after the primary ones in index order.
        let maxPrimary = els.filter { $0.run == .primary }.map(\.index).max()!
        let minSecondary = els.filter { $0.run == .secondary }.map(\.index).min()!
        XCTAssertGreaterThan(minSecondary, maxPrimary)
    }

    func testLowerLeftPlacementLeftAlignsAtMargin() {
        let doc = lowerThirdDoc()
        let els = Rig.layout(document: doc)
        let minX = els.map { $0.frame.minX }.min()!
        XCTAssertEqual(minX, doc.lowerThird.marginX, accuracy: 0.5)
    }

    func testStackAnchoredToLowerThird() {
        let doc = lowerThirdDoc()
        let els = Rig.layout(document: doc)
        let maxY = els.map { $0.frame.maxY }.max()!
        // Bottom of the block sits marginY above the frame bottom.
        XCTAssertEqual(maxY, doc.canvasHeight - doc.lowerThird.marginY, accuracy: 0.5)
    }

    func testDisabledLowerThirdMatchesCenteredLayout() {
        var doc = lowerThirdDoc()
        doc.lowerThird.enabled = false
        let viaDoc = Rig.layout(document: doc)
        let viaPlain = Rig.layout(text: doc.text, style: doc.style,
                                  granularity: .word, canvasSize: doc.canvasSize)
        XCTAssertEqual(viaDoc.count, viaPlain.count)
        XCTAssertEqual(viaDoc.first?.frame.origin.y, viaPlain.first?.frame.origin.y)
    }

    func testRendersLowerThirdFrame() {
        var doc = lowerThirdDoc()
        doc.lowerThird.barEnabled = true
        let renderer = FrameRenderer(document: doc)
        let ctx = renderer.makeBitmap(time: doc.clipDuration, pixelScale: 1, transparent: false)
        XCTAssertNotNil(ctx)
        XCTAssertNotNil(ctx?.makeImage())
    }

    func testDecodesDocumentWithoutLowerThirdKey() throws {
        // A document JSON from before lower-thirds still loads (feature off).
        let legacy = """
        {
          "text": "Salut",
          "style": { "fontName": "Helvetica Neue", "fontSize": 96,
                     "color": {"r":1,"g":1,"b":1,"a":1}, "tracking": 0,
                     "lineSpacing": 1.0, "alignment": "center" },
          "preset": { "name": "F", "kind": "fade", "granularity": "word",
                      "easing": "easeInOut", "spring": {"damping":0.5,"response":8},
                      "elementDuration": 0.6, "stagger": 0.04, "direction": "up",
                      "distance": 60, "startScale": 0.2, "startRotation": -25,
                      "startBlur": 14 },
          "canvasWidth": 1920, "canvasHeight": 1080,
          "background": {"r":0.06,"g":0.06,"b":0.08,"a":1},
          "fps": 30, "holdSeconds": 1.0
        }
        """
        let doc = try JSONDecoder().decode(KinetypeDocument.self, from: Data(legacy.utf8))
        XCTAssertFalse(doc.lowerThird.enabled)
        XCTAssertEqual(doc.text, "Salut")
    }
}
