import Foundation
import CoreGraphics
import CoreText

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
}

/// Splits the composed text into laid-out elements and re-flows them whenever the
/// text, style, canvas, or granularity changes. This is the "rig" — the animation
/// re-times automatically across the new element count.
public struct Rig {
    /// Lay out `text` with `style` inside `canvasSize`, split at `granularity`.
    ///
    /// Uses CoreText to measure each glyph run so per-character frames are
    /// typographically correct (tracking, real advances). The whole block is
    /// centered vertically and positioned horizontally per the alignment.
    public static func layout(text: String,
                              style: TextStyle,
                              granularity: Granularity,
                              canvasSize: CGSize) -> [LayoutElement] {
        let rawLines = text.components(separatedBy: "\n")
        // Drop trailing empty line artifacts but keep intentional blank lines
        // between content.
        let lines = rawLines

        let font = CTFontCreateWithName(style.fontName as CFString,
                                        CGFloat(style.fontSize), nil)
        let ascent = CTFontGetAscent(font)
        let descent = CTFontGetDescent(font)
        let leading = CTFontGetLeading(font)
        let lineHeight = (ascent + descent + leading) * CGFloat(style.lineSpacing)

        // Measure each line's width (advances + tracking between glyphs).
        func measure(_ s: String) -> CGFloat {
            if s.isEmpty { return 0 }
            let w = advanceWidth(of: s, font: font)
            let trackTotal = CGFloat(style.tracking) * CGFloat(max(s.count - 1, 0))
            return w + trackTotal
        }

        let totalHeight = lineHeight * CGFloat(lines.count)
        var y = (canvasSize.height - totalHeight) / 2  // top of the block

        var elements: [LayoutElement] = []
        var runningIndex = 0

        for (lineIdx, line) in lines.enumerated() {
            let lineWidth = measure(line)
            let startX: CGFloat
            switch style.alignment {
            case .leading:  startX = 0
            case .center:   startX = (canvasSize.width - lineWidth) / 2
            case .trailing: startX = canvasSize.width - lineWidth
            }
            let baselineY = y + ascent

            switch granularity {
            case .line:
                let frame = CGRect(x: startX, y: y, width: lineWidth, height: lineHeight)
                elements.append(LayoutElement(string: line, frame: frame,
                                              baselineY: ascent, index: runningIndex,
                                              line: lineIdx))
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
                                                  line: lineIdx))
                    runningIndex += 1
                    penX += w + CGFloat(style.tracking)  // trailing track before next token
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
                                                  line: lineIdx))
                    runningIndex += 1
                    penX += w + CGFloat(style.tracking)
                }
            }
            y += lineHeight
        }
        return elements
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
