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
    private let primaryFont: CTFont
    private let secondaryFont: CTFont
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    public init(document: KinetypeDocument) {
        self.document = document
        self.elements = Rig.layout(document: document)
        self.animator = Animator(preset: document.preset,
                                 elementCount: document.elementCount,
                                 holdSeconds: document.holdSeconds)
        self.primaryFont = CTFontCreateWithName(document.style.fontName as CFString,
                                                CGFloat(document.style.fontSize), nil)
        let sec = document.lowerThird.secondaryStyle
        self.secondaryFont = CTFontCreateWithName(sec.fontName as CFString,
                                                  CGFloat(sec.fontSize), nil)
    }

    /// The laid-out elements (exposed for the exporters / tests).
    public var layoutElements: [LayoutElement] { elements }

    private func style(for run: TextRun) -> TextStyle {
        run == .secondary ? document.lowerThird.secondaryStyle : document.style
    }
    private func font(for run: TextRun) -> CTFont {
        run == .secondary ? secondaryFont : primaryFont
    }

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

        // Lower-third background bar behind the text (fades with the animation).
        drawLowerThirdBar(in: ctx, time: time, canvasHeight: size.height)

        for el in elements {
            let st = animator.state(index: el.index, time: time)
            if st.opacity <= 0.001 { continue }

            let rstyle = style(for: el.run)
            let rfont = font(for: el.run)
            let c = rstyle.color
            let color = CGColor(red: c.r, green: c.g, blue: c.b,
                                alpha: c.a * st.opacity)

            // Element center in screen (y-down) coords.
            let centerScreen = CGPoint(x: el.frame.midX, y: el.frame.midY)

            if st.blur > 0.05 {
                drawBlurred(element: el, font: rfont, color: color, state: st,
                            style: rstyle, in: ctx, canvasSize: size, pixelScale: pixelScale)
                continue
            }

            ctx.saveGState()
            // Mask-reveal and the counter roll clip each glyph to its line box.
            if st.clipsToLineBox {
                let f = el.frame
                ctx.clip(to: CGRect(x: f.minX, y: size.height - f.maxY,
                                    width: f.width, height: f.height))
            }

            // Counter roll: render digits as a rolling odometer, non-digits fade.
            if st.odometer, let digit = Self.singleDigit(el.string) {
                drawOdometer(digit: digit, at: el, font: rfont, color: color,
                             reveal: st.reveal, style: rstyle,
                             in: ctx, canvasHeight: size.height)
                ctx.restoreGState()
                continue
            }

            // Mask-reveal rises from below by a full line-box height (so it fully
            // hides regardless of font size); other kinds use their own offset.
            var offset = st.offset
            if st.clipsToLineBox && !st.odometer {
                offset = CGSize(width: 0, height: (1 - st.reveal) * el.frame.height)
            }

            let pivotY = size.height - centerScreen.y
            ctx.translateBy(x: centerScreen.x + offset.width,
                            y: pivotY - offset.height)
            ctx.rotate(by: -st.rotation * .pi / 180)
            ctx.scaleBy(x: st.scale, y: st.scale)
            ctx.translateBy(x: -centerScreen.x, y: -pivotY)

            drawGlyphRun(el.string, at: el, font: rfont, color: color,
                         opacity: st.opacity, style: rstyle,
                         in: ctx, canvasHeight: size.height)
            ctx.restoreGState()
        }

        ctx.restoreGState()
    }

    // MARK: - Lower-third bar

    /// Opacity envelope for the bar: fades in over the first 0.3 s and, when an
    /// exit is enabled, fades back out across the exit window.
    private func barReveal(time t: Double) -> Double {
        let fadeIn = 0.3
        var a = min(max(t / fadeIn, 0), 1)
        if document.preset.exitEnabled {
            let exitDur = document.preset.exitTotalDuration(elementCount: document.elementCount)
            if t > animator.exitStart {
                let out = 1 - min(max((t - animator.exitStart) / max(exitDur, 0.0001), 0), 1)
                a = min(a, out)
            }
        }
        return a
    }

    private func drawLowerThirdBar(in ctx: CGContext, time: Double, canvasHeight: CGFloat) {
        let lt = document.lowerThird
        guard lt.enabled, lt.barEnabled, lt.barColor.a > 0, !elements.isEmpty else { return }

        let minX = elements.map { $0.frame.minX }.min()!
        let maxX = elements.map { $0.frame.maxX }.max()!
        let minY = elements.map { $0.frame.minY }.min()!
        let maxY = elements.map { $0.frame.maxY }.max()!

        let screen = CGRect(x: minX - lt.barPaddingX, y: minY - lt.barPaddingY,
                            width: (maxX - minX) + lt.barPaddingX * 2,
                            height: (maxY - minY) + lt.barPaddingY * 2)
        // Screen (y-down) → flipped context (y-up).
        let rect = CGRect(x: screen.minX, y: canvasHeight - screen.maxY,
                          width: screen.width, height: screen.height)

        let a = lt.barColor.a * barReveal(time: time)
        guard a > 0.001 else { return }
        let r = min(lt.barCornerRadius, min(rect.width, rect.height) / 2)
        let path = CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
        ctx.saveGState()
        ctx.addPath(path)
        ctx.setFillColor(CGColor(red: lt.barColor.r, green: lt.barColor.g,
                                 blue: lt.barColor.b, alpha: a))
        ctx.fillPath()
        ctx.restoreGState()
    }

    // MARK: - Glyph drawing

    /// Draw one element's string on its baseline. The context here is bottom-left
    /// origin (standard CoreText space). `opacity` fades the shadow and stroke
    /// with the glyph; `style` is the element's run style.
    private func drawGlyphRun(_ string: String, at el: LayoutElement,
                              font: CTFont, color: CGColor, opacity: Double,
                              style: TextStyle, in ctx: CGContext, canvasHeight: CGFloat) {
        let nsColor = NSColor(cgColor: color) ?? .white
        let line = CTLineCreateWithAttributedString(
            styledAttributedString(string, font: font, fill: nsColor,
                                   opacity: opacity, style: style))

        if style.shadowEnabled, style.shadowColor.a > 0 {
            let s = style.shadowColor
            let shadowCG = CGColor(red: s.r, green: s.g, blue: s.b, alpha: s.a * opacity)
            ctx.setShadow(offset: CGSize(width: style.shadowOffsetX,
                                         height: -style.shadowOffsetY),
                          blur: CGFloat(style.shadowBlur), color: shadowCG)
        }

        let baselineScreenY = el.frame.origin.y + el.baselineY
        let baselineCtxY = canvasHeight - baselineScreenY
        ctx.textPosition = CGPoint(x: el.frame.origin.x, y: baselineCtxY)
        CTLineDraw(line, ctx)
    }

    /// If `s` is exactly one ASCII digit, return its value 0–9, else nil.
    static func singleDigit(_ s: String) -> Int? {
        guard s.count == 1, let ch = s.first, ch.isNumber,
              let v = ch.wholeNumberValue, (0...9).contains(v) else { return nil }
        return v
    }

    /// Draw one digit as a vertical odometer. `reveal` goes 0 → 1; the wheel
    /// starts several digits above the target and rolls down to land on it.
    /// The caller has already clipped to the element's line box.
    private func drawOdometer(digit d: Int, at el: LayoutElement, font: CTFont,
                              color: CGColor, reveal e: Double, style: TextStyle,
                              in ctx: CGContext, canvasHeight: CGFloat) {
        let rollDigits = 12.0                       // a bit more than one full turn
        let value = Double(d) + (1 - e) * rollDigits
        let top = Int(floor(value))
        let frac = CGFloat(value - Double(top))
        let rowH = el.frame.height
        let baselineScreenY = el.frame.origin.y + el.baselineY
        let fill = NSColor(cgColor: color) ?? .white

        func draw(_ n: Int, shift: CGFloat) {
            let s = String((n % 10 + 10) % 10)
            let line = CTLineCreateWithAttributedString(
                styledAttributedString(s, font: font, fill: fill,
                                       opacity: color.alpha, style: style))
            ctx.textPosition = CGPoint(x: el.frame.origin.x,
                                       y: canvasHeight - (baselineScreenY + shift))
            CTLineDraw(line, ctx)
        }
        // Current digit sliding down and the next one arriving from above.
        draw(top, shift: frac * rowH)
        draw(top - 1, shift: frac * rowH - rowH)
    }

    /// Build the attributed string for a glyph run, applying tracking and (when
    /// enabled) a CoreText outline stroke. A negative `strokeWidth` percentage
    /// tells CoreText to *fill and stroke* rather than replace the fill.
    private func styledAttributedString(_ string: String, font: CTFont,
                                        fill: NSColor, opacity: Double,
                                        style: TextStyle) -> NSAttributedString {
        var attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: fill,
            .kern: style.tracking,
        ]
        if style.strokeEnabled, style.strokeWidth > 0, style.fontSize > 0 {
            let sc = style.strokeColor
            attrs[.strokeColor] = NSColor(srgbRed: sc.r, green: sc.g, blue: sc.b,
                                          alpha: sc.a * opacity)
            attrs[.strokeWidth] = -(style.strokeWidth / style.fontSize) * 100
        }
        return NSAttributedString(string: string, attributes: attrs)
    }

    /// Render a blurred element via Core Image, then composite it. Used by the
    /// blur-in preset so the export matches the preview.
    private func drawBlurred(element el: LayoutElement, font: CTFont, color: CGColor,
                             state st: ElementState, style: TextStyle, in ctx: CGContext,
                             canvasSize: CGSize, pixelScale: CGFloat) {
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

        let baselineY = CGFloat(h) - (el.baselineY + pad)
        elCtx.textPosition = CGPoint(x: pad, y: baselineY)
        let nsColor = NSColor(cgColor: color) ?? .white
        let attr = styledAttributedString(el.string, font: font,
                                          fill: nsColor, opacity: st.opacity, style: style)
        CTLineDraw(CTLineCreateWithAttributedString(attr), elCtx)

        guard let raw = elCtx.makeImage() else { return }
        let ci = CIImage(cgImage: raw)
        guard let blur = CIFilter(name: "CIGaussianBlur") else { return }
        blur.setValue(ci, forKey: kCIInputImageKey)
        blur.setValue(st.blur, forKey: kCIInputRadiusKey)
        guard let out = blur.outputImage else { return }
        let cropped = out.cropped(to: ci.extent)
        guard let blurredCG = ciContext.createCGImage(cropped, from: ci.extent) else { return }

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
