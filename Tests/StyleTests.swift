import XCTest
import CoreGraphics
@testable import LeKinetype

/// Shadow + stroke: durable decoding and a render smoke test proving a frame
/// with both effects enabled rasterizes cleanly through the shared renderer.
final class StyleTests: XCTestCase {

    func testDecodesLegacyStyleWithoutEffectKeys() throws {
        let legacy = """
        {
          "fontName": "Helvetica Neue",
          "fontSize": 96,
          "color": { "r": 1, "g": 1, "b": 1, "a": 1 },
          "tracking": 0,
          "lineSpacing": 1.0,
          "alignment": "center"
        }
        """
        let s = try JSONDecoder().decode(TextStyle.self, from: Data(legacy.utf8))
        XCTAssertFalse(s.shadowEnabled)
        XCTAssertFalse(s.strokeEnabled)
        XCTAssertEqual(s.shadowOffsetY, 6, accuracy: 1e-9)   // defaulted
        XCTAssertEqual(s.strokeWidth, 3, accuracy: 1e-9)      // defaulted
    }

    func testStyleRoundTrips() throws {
        var s = TextStyle()
        s.shadowEnabled = true
        s.shadowColor = RGBAColor(r: 0.1, g: 0.1, b: 0.1, a: 0.7)
        s.shadowBlur = 12
        s.shadowOffsetX = -4
        s.shadowOffsetY = 10
        s.strokeEnabled = true
        s.strokeColor = RGBAColor(r: 0.9, g: 0.1, b: 0.1, a: 1)
        s.strokeWidth = 5
        let back = try JSONDecoder().decode(TextStyle.self,
                                            from: JSONEncoder().encode(s))
        XCTAssertEqual(back, s)
    }

    func testRendersFrameWithShadowAndStroke() {
        var doc = KinetypeDocument()
        doc.text = "AB"
        doc.canvasWidth = 400
        doc.canvasHeight = 200
        doc.style.fontSize = 80
        doc.style.shadowEnabled = true
        doc.style.strokeEnabled = true
        doc.style.strokeWidth = 4
        let renderer = FrameRenderer(document: doc)
        let ctx = renderer.makeBitmap(time: doc.clipDuration, pixelScale: 1,
                                      transparent: true)
        XCTAssertNotNil(ctx, "a frame with shadow + stroke should rasterize")
        XCTAssertNotNil(ctx?.makeImage())
    }
}
