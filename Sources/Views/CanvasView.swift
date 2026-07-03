import SwiftUI
import AppKit

/// A pixel-accurate preview backed by the same `FrameRenderer` the exporters
/// use — what Jac sees is what exports. Wrapped as an `NSView` so drawing runs
/// through Core Graphics rather than SwiftUI's text layout (which would diverge
/// from the render).
struct CanvasView: NSViewRepresentable {
    var document: KinetypeDocument
    var time: Double

    func makeNSView(context: Context) -> RenderNSView {
        let v = RenderNSView()
        v.document = document
        v.time = time
        return v
    }

    func updateNSView(_ nsView: RenderNSView, context: Context) {
        nsView.document = document
        nsView.time = time
        nsView.needsDisplay = true
    }
}

final class RenderNSView: NSView {
    var document = KinetypeDocument() { didSet { needsDisplay = true } }
    var time: Double = 0

    override var isFlipped: Bool { true }
    override var wantsUpdateLayer: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let bounds = self.bounds

        // Letterbox the canvas into the view, preserving aspect ratio.
        let canvas = document.canvasSize
        let scale = min(bounds.width / canvas.width, bounds.height / canvas.height)
        let drawW = canvas.width * scale
        let drawH = canvas.height * scale
        let originX = (bounds.width - drawW) / 2
        let originY = (bounds.height - drawH) / 2

        // Checkerboard behind, so transparency is legible when previewing alpha
        // (the document background is drawn opaque by the renderer, so this only
        // peeks around the letterbox — but it reads as a proper motion canvas).
        ctx.saveGState()
        ctx.setFillColor(NSColor(white: 0.05, alpha: 1).cgColor)
        ctx.fill(bounds)
        ctx.restoreGState()

        let renderer = FrameRenderer(document: document)
        ctx.saveGState()
        // Our view is flipped (y-down); FrameRenderer expects a top-left origin
        // context at pixelScale. Translate to the letterbox origin then draw.
        ctx.translateBy(x: originX, y: originY)
        renderer.draw(in: ctx, time: time, pixelScale: scale, transparent: false)
        ctx.restoreGState()

        // Subtle frame around the canvas.
        ctx.setStrokeColor(NSColor(white: 1, alpha: 0.08).cgColor)
        ctx.stroke(CGRect(x: originX, y: originY, width: drawW, height: drawH),
                   width: 1)
    }
}
