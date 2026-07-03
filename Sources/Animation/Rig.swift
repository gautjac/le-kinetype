import Foundation
import CoreGraphics
import CoreText

/// Which run an element belongs to — the primary (name) line or the lower-third
/// secondary (role) line. The renderer draws each with its own style.
public enum TextRun: String, Sendable, Equatable {
    case primary
    case secondary
}

/// One animatable element (a character, word, or line) with its resolved layout
/// frame in canvas coordinates and its index in the stagger order.
public struct LayoutElement: Sendable, Equatable {
    public var string: String
    /// The element's origin+size in canvas points (top-left origin, y-down),
    /// where the pen sits for drawing the glyph run.
    public var frame: CGRect
    /// The x offset of the baseline pen within `frame` (for CoreText drawing).
    public var baselineY: CGFloat
    /// 0-based index in the stagger order.
    public var index: Int
    /// Which visible line this element belongs to (for line-granularity).
    public var line: Int
    /// Which run (primary name / secondary role) this element belongs to.
    public var run: TextRun

    public init(string: String, frame: CGRect, baselineY: CGFloat,
                index: Int, line: Int, run: TextRun = .primary) {
        self.string = string
        self.frame = frame
        self.baselineY = baselineY
        self.index = index
        self.line = line
        self.run = run
    }
}

/// Splits the composed text into laid-out elements and re-flows them whenever the
/// text, style, canvas, or granularity changes. This is the "rig" — the animation
/// re-times automatically across the new element count.
public struct Rig {

    // MARK: - Public layout

    /// Lay out `text` with `style` inside `canvasSize`, split at `granularity`,
    /// as a single vertically-centered block (the default title layout).
    public static func layout(text: String,
                              style: TextStyle,
                              granularity: Granularity,
                              canvasSize: CGSize) -> [LayoutElement] {
        let h = blockHeight(text: text, style: style)
        let top = (canvasSize.height - h) / 2
        return layoutRun(text: text, style: style, granularity: granularity,
                         canvasSize: canvasSize, blockTopY: top,
                         startIndex: 0, run: .primary, alignmentOverride: nil)
    }

    /// Lay out a full document: the primary block, plus — in lower-third mode —
    /// a secondary role line beneath it, the whole stack anchored low and left
    /// or centered. Secondary elements continue the stagger indices.
    public static func layout(document: KinetypeDocument) -> [LayoutElement] {
        let canvas = document.canvasSize
        let g = document.preset.granularity
        let lt = document.lowerThird

        guard lt.enabled else {
            return layout(text: document.text, style: document.style,
                          granularity: g, canvasSize: canvas)
        }

        let hasSecondary = !lt.secondaryText.isEmpty
        let primH = blockHeight(text: document.text, style: document.style)
        let secH = hasSecondary ? blockHeight(text: lt.secondaryText, style: lt.secondaryStyle) : 0
        let gap = hasSecondary ? lt.gap : 0
        let total = primH + gap + secH

        // Anchor the stack so its bottom sits `marginY` above the frame bottom.
        let primTop = (canvas.height - lt.marginY) - total
        let override: TextAlignment? = (lt.placement == .lowerLeft) ? .leading : nil

        var els = layoutRun(text: document.text, style: document.style, granularity: g,
                            canvasSize: canvas, blockTopY: primTop,
                            startIndex: 0, run: .primary, alignmentOverride: override)
        if hasSecondary {
            let secTop = primTop + primH + gap
            els += layoutRun(text: lt.secondaryText, style: lt.secondaryStyle, granularity: g,
                             canvasSize: canvas, blockTopY: secTop,
                             startIndex: els.count, run: .secondary,
                             alignmentOverride: override)
        }

        // Lower-left: shift the whole stack so its left edge sits at marginX.
        if lt.placement == .lowerLeft, let minX = els.map({ $0.frame.minX }).min() {
            let dx = lt.marginX - minX
            if dx != 0 {
                els = els.map { var e = $0; e.frame.origin.x += dx; return e }
            }
        }
        return els
    }

    /// Number of animatable elements for a given text/granularity, without doing
    /// a full CoreText layout. Used by the rig to re-time animations cheaply.
    public static func elementCount(text: String, granularity: Granularity) -> Int {
        let lines = text.components(separatedBy: "\n")
        switch granularity {
        case .line:
            return lines.count
        case .word:
            return lines.reduce(0) { $0 + splitWords($1).filter { !$0.isSpace }.count }
        case .character:
            return lines.reduce(0) { acc, line in
                acc + line.filter { $0 != " " }.count
            }
        }
    }

    // MARK: - Metrics

    struct LineMetrics { var ascent, descent, leading, lineHeight: CGFloat }

    static func metrics(for style: TextStyle) -> LineMetrics {
        let font = CTFontCreateWithName(style.fontName as CFString,
                                        CGFloat(style.fontSize), nil)
        let ascent = CTFontGetAscent(font)
        let descent = CTFontGetDescent(font)
        let leading = CTFontGetLeading(font)
        let lineHeight = (ascent + descent + leading) * CGFloat(style.lineSpacing)
        return LineMetrics(ascent: ascent, descent: descent,
                           leading: leading, lineHeight: lineHeight)
    }

    /// Total height of a text block (used to place/center/stack blocks).
    static func blockHeight(text: String, style: TextStyle) -> CGFloat {
        let lines = text.components(separatedBy: "\n")
        return metrics(for: style).lineHeight * CGFloat(lines.count)
    }

    // MARK: - Core layout

    /// Lay out one run of text with its own style, starting at `blockTopY`
    /// (top of the block, screen y-down), numbering elements from `startIndex`.
    static func layoutRun(text: String,
                          style: TextStyle,
                          granularity: Granularity,
                          canvasSize: CGSize,
                          blockTopY: CGFloat,
                          startIndex: Int,
                          run: TextRun,
                          alignmentOverride: TextAlignment?) -> [LayoutElement] {
        let lines = text.components(separatedBy: "\n")
        let font = CTFontCreateWithName(style.fontName as CFString,
                                        CGFloat(style.fontSize), nil)
        let m = metrics(for: style)
        let ascent = m.ascent
        let lineHeight = m.lineHeight
        let alignment = alignmentOverride ?? style.alignment

        func measure(_ s: String) -> CGFloat {
            if s.isEmpty { return 0 }
            let w = advanceWidth(of: s, font: font)
            let trackTotal = CGFloat(style.tracking) * CGFloat(max(s.count - 1, 0))
            return w + trackTotal
        }

        var y = blockTopY
        var elements: [LayoutElement] = []
        var runningIndex = startIndex

        for (lineIdx, line) in lines.enumerated() {
            let lineWidth = measure(line)
            let startX: CGFloat
            switch alignment {
            case .leading:  startX = 0
            case .center:   startX = (canvasSize.width - lineWidth) / 2
            case .trailing: startX = canvasSize.width - lineWidth
            }

            switch granularity {
            case .line:
                let frame = CGRect(x: startX, y: y, width: lineWidth, height: lineHeight)
                elements.append(LayoutElement(string: line, frame: frame,
                                              baselineY: ascent, index: runningIndex,
                                              line: lineIdx, run: run))
                runningIndex += 1

            case .word:
                var penX = startX
                let words = splitWords(line)
                let spaceW = advanceWidth(of: " ", font: font) + CGFloat(style.tracking)
                for token in words {
                    if token.isSpace {
                        penX += spaceW * CGFloat(token.string.count)
                        continue
                    }
                    let w = measure(token.string)
                    let frame = CGRect(x: penX, y: y, width: w, height: lineHeight)
                    elements.append(LayoutElement(string: token.string, frame: frame,
                                                  baselineY: ascent, index: runningIndex,
                                                  line: lineIdx, run: run))
                    runningIndex += 1
                    penX += w + CGFloat(style.tracking)
                }

            case .character:
                var penX = startX
                for ch in line {
                    let s = String(ch)
                    let w = advanceWidth(of: s, font: font)
                    if ch == " " {
                        penX += w + CGFloat(style.tracking)
                        continue
                    }
                    let frame = CGRect(x: penX, y: y, width: w, height: lineHeight)
                    elements.append(LayoutElement(string: s, frame: frame,
                                                  baselineY: ascent, index: runningIndex,
                                                  line: lineIdx, run: run))
                    runningIndex += 1
                    penX += w + CGFloat(style.tracking)
                }
            }
            y += lineHeight
        }
        return elements
    }

    // MARK: - Helpers

    struct Token { var string: String; var isSpace: Bool }

    /// Split a line into word tokens and space tokens, preserving runs of spaces.
    static func splitWords(_ line: String) -> [Token] {
        var tokens: [Token] = []
        var current = ""
        var currentIsSpace: Bool? = nil
        for ch in line {
            let sp = (ch == " ")
            if currentIsSpace == nil { currentIsSpace = sp }
            if sp == currentIsSpace {
                current.append(ch)
            } else {
                tokens.append(Token(string: current, isSpace: currentIsSpace!))
                current = String(ch)
                currentIsSpace = sp
            }
        }
        if !current.isEmpty, let s = currentIsSpace {
            tokens.append(Token(string: current, isSpace: s))
        }
        return tokens
    }

    static func advanceWidth(of s: String, font: CTFont) -> CGFloat {
        let attr = NSAttributedString(string: s, attributes: [.font: font])
        let line = CTLineCreateWithAttributedString(attr)
        return CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    }
}
