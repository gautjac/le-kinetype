import SwiftUI
import AppKit

/// A pixel-accurate preview backed by the same `FrameRenderer` the exporters
/// use — what Jac sees is what exports. Wrapped as an `NSView` so drawing runs
/// through Core Graphics rather than SwiftUI's text layout (which would diverge
/// from the render).
///
/// The optional reference still and title-safe guides are design aids drawn only
/// in the preview — they are never part of an export.
struct CanvasView: NSViewRepresentable {
    var document: KinetypeDocument
    var time: Double
    var referenceImage: NSImage? = nil
    var referenceOpacity: Double = 0.6
    var showSafeGuides: Bool = false

    func makeNSView(context: Context) -> RenderNSView {
        let v = RenderNSView()
        apply(to: v)
        return v
    }

    func updateNSView(_ nsView: RenderNSView, context: Context) {
        apply(to: nsView)
        nsView.needsDisplay = true
    }

    private func apply(to v: RenderNSView) {
        v.document = document
        v.time = time
        v.referenceImage = referenceImage
        v.referenceOpacity = referenceOpacity
        v.showSafeGuides = showSafeGuides
    }
}

final class RenderNSView: NSView {
    var document = KinetypeDocument() { didSet { needsDisplay = true } }
    var time: Double = 0
    var referenceImage: NSImage?
    var referenceOpacity: Double = 0.6
    var showSafeGuides = false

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
        let canvasRect = CGRect(x: originX, y: originY, width: drawW, height: drawH)

        // Dark surround behind the letterboxed canvas.
        ctx.saveGState()
        ctx.setFillColor(NSColor(white: 0.05, alpha: 1).cgColor)
        ctx.fill(bounds)
        ctx.restoreGState()

        // Reference still (design aid): fill the canvas rect behind the title.
        let hasReference = drawReference(in: ctx, canvasRect: canvasRect)

        let renderer = FrameRenderer(document: document)
        ctx.saveGState()
        // Our view is flipped (y-down); FrameRenderer expects a top-left origin
        // context at pixelScale. Translate to the letterbox origin then draw.
        // When a reference is shown, render the title transparent so the still
        // reads through the document background.
        ctx.translateBy(x: originX, y: originY)
        renderer.draw(in: ctx, time: time, pixelScale: scale, transparent: hasReference)
        ctx.restoreGState()

        // Subtle frame around the canvas.
        ctx.setStrokeColor(NSColor(white: 1, alpha: 0.08).cgColor)
        ctx.stroke(canvasRect, width: 1)

        if showSafeGuides { drawSafeGuides(in: ctx, canvasRect: canvasRect) }
    }

    /// Draw the reference still to fill the canvas rect (aspect-fill, clipped).
    /// Returns whether a reference was drawn.
    private func drawReference(in ctx: CGContext, canvasRect: CGRect) -> Bool {
        guard let img = referenceImage,
              let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil)
        else { return false }
        ctx.saveGState()
        ctx.clip(to: canvasRect)
        let iw = CGFloat(cg.width), ih = CGFloat(cg.height)
        let s = max(canvasRect.width / iw, canvasRect.height / ih)   // aspect-fill
        let w = iw * s, h = ih * s
        let x = canvasRect.midX - w / 2, y = canvasRect.midY - h / 2
        ctx.setAlpha(CGFloat(referenceOpacity))
        // The view is flipped (y-down); draw upright by flipping this image rect.
        ctx.saveGState()
        ctx.translateBy(x: 0, y: y + h)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(cg, in: CGRect(x: x, y: 0, width: w, height: h))
        ctx.restoreGState()
        ctx.restoreGState()
        return true
    }

    /// Broadcast safe areas: action-safe (90%, 5% inset) and title-safe
    /// (80%, 10% inset), plus center marks.
    private func drawSafeGuides(in ctx: CGContext, canvasRect: CGRect) {
        func insetRect(_ f: CGFloat) -> CGRect {
            canvasRect.insetBy(dx: canvasRect.width * f, dy: canvasRect.height * f)
        }
        ctx.saveGState()
        ctx.setLineWidth(1)

        ctx.setStrokeColor(NSColor.systemYellow.withAlphaComponent(0.35).cgColor)
        ctx.stroke(insetRect(0.05))   // action-safe
        ctx.setStrokeColor(NSColor.systemYellow.withAlphaComponent(0.55).cgColor)
        ctx.stroke(insetRect(0.10))   // title-safe

        // Center crosshair.
        ctx.setStrokeColor(NSColor(white: 1, alpha: 0.25).cgColor)
        let cx = canvasRect.midX, cy = canvasRect.midY
        let m: CGFloat = 14
        ctx.move(to: CGPoint(x: cx - m, y: cy)); ctx.addLine(to: CGPoint(x: cx + m, y: cy))
        ctx.move(to: CGPoint(x: cx, y: cy - m)); ctx.addLine(to: CGPoint(x: cx, y: cy + m))
        ctx.strokePath()

        ctx.restoreGState()
    }
}
