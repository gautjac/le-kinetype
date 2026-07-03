import XCTest
import CoreGraphics
@testable import LeKinetype

/// Ground-truth cross-check: the per-glyph FCPXML must move each glyph exactly
/// where the shared renderer (i.e. the ProRes export) draws it. We measure the
/// glyph's real on-screen centroid at two times and assert the exporter's
/// Position delta matches the measured pixel delta. This is the check that keeps
/// the FCP output faithful to the preview.
final class GlyphFCPXMLGroundTruthTests: XCTestCase {

    private struct Centroid { var col: Double; var row: Double }

    /// Alpha-weighted centroid (col, row) of a bottom-left-origin bitmap.
    /// Row is y-up (higher row = higher on screen); col is x (left→right).
    private func centroid(_ ctx: CGContext) -> Centroid {
        let data = ctx.data!
        let w = ctx.width, h = ctx.height, bpr = ctx.bytesPerRow
        let p = data.bindMemory(to: UInt8.self, capacity: bpr * h)
        var cs = 0.0, rs = 0.0, ws = 0.0
        for row in 0..<h {
            for col in 0..<w {
                let a = Double(p[row * bpr + col * 4 + 3])
                if a > 30 { cs += Double(col) * a; rs += Double(row) * a; ws += a }
            }
        }
        return Centroid(col: cs / ws, row: rs / ws)
    }

    /// FCP position (center origin, y-up) that the exporter emits for element 0.
    private func exporterFCPPosition(_ d: KinetypeDocument, at t: Double) -> (Double, Double) {
        let els = Rig.layout(document: d)
        let a = Animator(preset: d.preset, elementCount: d.elementCount, holdSeconds: d.holdSeconds)
        let el = els[0]
        let s = a.state(index: el.index, time: t)
        let baseX = el.frame.midX - d.canvasWidth / 2
        let baseY = d.canvasHeight / 2 - el.frame.midY
        return (baseX + s.offset.width, baseY - s.offset.height)
    }

    private func base(_ kind: AnimationKind, _ dir: SlideDirection) -> KinetypeDocument {
        var d = KinetypeDocument()
        d.text = "A"
        d.canvasWidth = 400; d.canvasHeight = 200
        d.style.fontSize = 80
        d.preset = AnimationPreset(name: "T", kind: kind, granularity: .character,
                                   easing: .linear, elementDuration: 0.5, stagger: 0,
                                   direction: dir, distance: 60)
        d.holdSeconds = 0.2
        return d
    }

    /// The exporter's position *delta* between two times must equal the glyph's
    /// real on-screen movement, in both axes, within a couple of pixels.
    private func assertMatchesRender(_ d: KinetypeDocument, t1: Double, t2: Double,
                                     file: StaticString = #filePath, line: UInt = #line) {
        let r = FrameRenderer(document: d)
        let c1 = centroid(r.makeBitmap(time: t1, pixelScale: 1, transparent: true)!)
        let c2 = centroid(r.makeBitmap(time: t2, pixelScale: 1, transparent: true)!)
        // Screen movement in FCP axes: x = col (same direction), y = row (y-up).
        let dxScreen = c2.col - c1.col
        let dyScreen = c2.row - c1.row

        let p1 = exporterFCPPosition(d, at: t1)
        let p2 = exporterFCPPosition(d, at: t2)
        let dxExport = p2.0 - p1.0
        let dyExport = p2.1 - p1.1

        XCTAssertEqual(dxExport, dxScreen, accuracy: 2.5,
                       "X: exporter Δ\(dxExport) vs rendered Δ\(dxScreen)", file: file, line: line)
        XCTAssertEqual(dyExport, dyScreen, accuracy: 2.5,
                       "Y: exporter Δ\(dyExport) vs rendered Δ\(dyScreen)", file: file, line: line)
    }

    func testVerticalMotionMatchesRender() {
        assertMatchesRender(base(.rise, .up), t1: 0.15, t2: 0.5)
    }

    func testHorizontalMotionMatchesRender() {
        assertMatchesRender(base(.slide, .left), t1: 0.15, t2: 0.5)
    }
}
