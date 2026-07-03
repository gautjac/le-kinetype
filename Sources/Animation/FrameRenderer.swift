import Foundation
import CoreGraphics
import CoreText
import CoreImage
import AppKit

/// Draws a single frame of a `KinetypeDocument` into a Core Graphics context.
///
/// This is the one place text is rasterized. The SwiftUI preview renders through
/// it (so what Jac sees is what exports), and both the ProRes and PNG exporters
/// call it frame-by-frame.
public struct FrameRenderer: @unchecked Sendable {
    public let document: KinetypeDocument
    private let elements: [LayoutElement]
    private let animator: Animator
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    public init(document: KinetypeDocument) {
        self.document = document
        self.elements = Rig.layout(text: document.text,
                                   style: document.style,
                                   granularity: document.preset.granularity,
                                   canvasSize: document.canvasSize)
        self.animator = Animator(preset: document.preset,
                                 elementCount: document.elementCount,
                                 holdSeconds: document.holdSeconds)
    }

    /// The laid-out elements (exposed for the exporters / tests).
    public var layoutElements: [LayoutElement] { elements }

    /// Render one frame at `time` (seconds). If `transparent` is true the
    /// background is left clear (for ProRes 4444 / PNG alpha); otherwise the
    /// document background color is filled.
    ///
    /// The context is expected to be a top-left-origin bitmap at `pixelScale`
    /// (so a 1920×1080 canvas at scale 2 draws into a 3840×2160 context).
    public func draw(in ctx: CGContext, time: Double, pixelScale: CGFloat,
                     transparent: Bool) {
        let size = document.canvasSize

        ctx.saveGState()
        ctx.scaleBy(x: pixelScale, y: pixelScale)

        // Core Graphics is y-up; our layout is y-down (top-left). Flip so we can
        // reason in screen coordinates.
        ctx.translateBy(x: 0, y: size.height)
        ctx.scaleBy(x: 1, y: -1)

        if !transparent {
            let bg = document.background
            ctx.setFillColor(red: bg.r, green: bg.g, blue: bg.b, alpha: bg.a)
            ctx.fill(CGRect(origin: .zero, size: size))
        }

        let font = CTFontCreateWithName(document.style.fontName as CFString,
                                        CGFloat(document.style.fontSize), nil)
        let c = document.style.color

        for el in elements {
            let st = animator.state(index: el.index, time: time)
            if st.opacity <= 0.001 { continue }

            let color = CGColor(red: c.r, green: c.g, blue: c.b,
                                alpha: c.a * st.opacity)

            // Element center in screen (y-down) coords.
            let centerScreen = CGPoint(x: el.frame.midX, y: el.frame.midY)

            if st.blur > 0.05 {
                drawBlurred(element: el, font: font, color: color, state: st,
                            in: ctx, canvasSize: size, pixelScale: pixelScale)
                continue
            }

            ctx.saveGState()
            // Move to element center, apply scale/rotation/offset, move back.
            // Remember: we are in a flipped (y-down at this point? no) space.
            // After the flip above, the context origin is bottom-left and y is
            // up again for drawing text with CoreText. Convert screen-y to
            // context-y for the transform pivot.
            let pivotY = size.height - centerScreen.y
            ctx.translateBy(x: centerScreen.x + st.offset.width,
                            y: pivotY - st.offset.height)
            ctx.rotate(by: -st.rotation * .pi / 180)
            ctx.scaleBy(x: st.scale, y: st.scale)
            ctx.translateBy(x: -centerScreen.x, y: -pivotY)

            drawGlyphRun(el.string, at: el, font: font, color: color,
                         in: ctx, canvasHeight: size.height)
            ctx.restoreGState()
        }

        ctx.restoreGState()
    }

    // MARK: - Glyph drawing

    /// Draw one element's string on its baseline. The context here is bottom-left
    /// origin (standard CoreText space).
    private func drawGlyphRun(_ string: String, at el: LayoutElement,
                              font: CTFont, color: CGColor,
                              in ctx: CGContext, canvasHeight: CGFloat) {
        let nsColor = NSColor(cgColor: color) ?? .white
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: nsColor,
            .kern: document.style.tracking,
        ]
        let attr = NSAttributedString(string: string, attributes: attrs)
        let line = CTLineCreateWithAttributedString(attr)

        // Baseline position: el.frame.origin is top-left in screen space; the
        // baseline sits `el.baselineY` below the top. Convert to context (y-up).
        let baselineScreenY = el.frame.origin.y + el.baselineY
        let baselineCtxY = canvasHeight - baselineScreenY
        ctx.textPosition = CGPoint(x: el.frame.origin.x, y: baselineCtxY)
        CTLineDraw(line, ctx)
    }

    /// Render a blurred element via Core Image, then composite it. Used by the
    /// blur-in preset so the export matches the preview.
    private func drawBlurred(element el: LayoutElement, font: CTFont, color: CGColor,
                             state st: ElementState, in ctx: CGContext,
                             canvasSize: CGSize, pixelScale: CGFloat) {
        // Rasterize the single element into its own small bitmap with padding
        // for the blur bleed, blur it, then draw it back at its home position.
        let pad = CGFloat(st.blur) * 3 + 4
        let w = Int((el.frame.width + pad * 2))
        let h = Int((el.frame.height + pad * 2))
        guard w > 0, h > 0 else { return }

        let cs = CGColorSpaceCreateDeviceRGB()
        guard let elCtx = CGContext(data: nil, width: w, height: h,
                                    bitsPerComponent: 8, bytesPerRow: 0,
                                    space: cs,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return }

        // Draw the glyphs into the small context, baseline offset by pad.
        let baselineY = CGFloat(h) - (el.baselineY + pad)
        elCtx.textPosition = CGPoint(x: pad, y: baselineY)
        let nsColor = NSColor(cgColor: color) ?? .white
        let attr = NSAttributedString(string: el.string, attributes: [
            .font: font, .foregroundColor: nsColor, .kern: document.style.tracking,
        ])
        CTLineDraw(CTLineCreateWithAttributedString(attr), elCtx)

        guard let raw = elCtx.makeImage() else { return }
        let ci = CIImage(cgImage: raw)
        guard let blur = CIFilter(name: "CIGaussianBlur") else { return }
        blur.setValue(ci, forKey: kCIInputImageKey)
        blur.setValue(st.blur, forKey: kCIInputRadiusKey)
        guard let out = blur.outputImage else { return }
        // Keep the original extent (blur expands it).
        let cropped = out.cropped(to: ci.extent)
        guard let blurredCG = ciContext.createCGImage(cropped, from: ci.extent) else { return }

        // Composite at the element's home position (context is bottom-left).
        let drawRect = CGRect(
            x: el.frame.origin.x - pad + st.offset.width,
            y: canvasSize.height - (el.frame.origin.y + el.frame.height) - pad - st.offset.height,
            width: CGFloat(w), height: CGFloat(h))
        ctx.saveGState()
        ctx.setAlpha(st.opacity)
        ctx.draw(blurredCG, in: drawRect)
        ctx.restoreGState()
    }

    // MARK: - Bitmap convenience

    /// Render a frame to a standalone premultiplied-RGBA bitmap context.
    public func makeBitmap(time: Double, pixelScale: CGFloat,
                           transparent: Bool) -> CGContext? {
        let w = Int((document.canvasWidth * Double(pixelScale)).rounded())
        let h = Int((document.canvasHeight * Double(pixelScale)).rounded())
        guard w > 0, h > 0 else { return nil }
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(data: nil, width: w, height: h,
                                  bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        ctx.clear(CGRect(x: 0, y: 0, width: w, height: h))
        draw(in: ctx, time: time, pixelScale: pixelScale, transparent: transparent)
        return ctx
    }
}
