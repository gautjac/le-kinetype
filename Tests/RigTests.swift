import XCTest
import CoreGraphics
@testable import LeKinetype

final class RigTests: XCTestCase {

    func testElementCountByGranularity() {
        let text = "Bonjour le monde\ndeux"
        // Characters (spaces excluded): "Bonjourlemonde" = 14, "deux" = 4 → 18
        XCTAssertEqual(Rig.elementCount(text: text, granularity: .character), 18)
        // Words: Bonjour, le, monde, deux → 4
        XCTAssertEqual(Rig.elementCount(text: text, granularity: .word), 4)
        // Lines: 2
        XCTAssertEqual(Rig.elementCount(text: text, granularity: .line), 2)
    }

    func testWordSplitPreservesSpacing() {
        let tokens = Rig.splitWords("a  bb c")
        let words = tokens.filter { !$0.isSpace }.map(\.string)
        XCTAssertEqual(words, ["a", "bb", "c"])
        // Double space between a and bb is preserved as one space token of len 2.
        let spaces = tokens.filter { $0.isSpace }
        XCTAssertTrue(spaces.contains { $0.string.count == 2 })
    }

    /// Rig reflow: when the text changes, the animation re-times across the new
    /// element count (the differentiator).
    func testReflowRetimesTotalDuration() {
        var doc = KinetypeDocument()
        doc.preset = AnimationPreset(name: "T", kind: .fade, granularity: .character,
                                     elementDuration: 0.5, stagger: 0.1)
        doc.text = "abc"   // 3 chars → 0.5 + 0.1*2 = 0.7
        XCTAssertEqual(doc.animationDuration, 0.7, accuracy: 1e-9)

        doc.text = "abcdef"   // 6 chars → 0.5 + 0.1*5 = 1.0
        XCTAssertEqual(doc.animationDuration, 1.0, accuracy: 1e-9)

        // Element count reflows with granularity too.
        doc.preset.granularity = .word
        doc.text = "un deux"   // 2 words → 0.5 + 0.1 = 0.6
        XCTAssertEqual(doc.animationDuration, 0.6, accuracy: 1e-9)
    }

    func testLayoutProducesExpectedElementCount() {
        var style = TextStyle()
        style.fontName = "Helvetica"
        style.fontSize = 80
        let els = Rig.layout(text: "AB", style: style, granularity: .character,
                             canvasSize: CGSize(width: 1920, height: 1080))
        XCTAssertEqual(els.count, 2)
        // Indices are sequential.
        XCTAssertEqual(els.map(\.index), [0, 1])
        // A precedes B horizontally.
        XCTAssertLessThan(els[0].frame.minX, els[1].frame.minX)
        // Frames have positive size.
        for e in els {
            XCTAssertGreaterThan(e.frame.width, 0)
            XCTAssertGreaterThan(e.frame.height, 0)
        }
    }

    func testStaggerOrdering() {
        let preset = AnimationPreset(name: "T", kind: .fade, granularity: .character,
                                     elementDuration: 0.5, stagger: 0.1)
        let animator = Animator(preset: preset)
        // At t=0.05, element 0 has started, element 2 has not.
        XCTAssertGreaterThan(animator.localProgress(index: 0, time: 0.05), 0)
        XCTAssertEqual(animator.localProgress(index: 2, time: 0.05), 0, accuracy: 1e-9)
        // Element 0 finishes before element 2.
        XCTAssertEqual(animator.localProgress(index: 0, time: 0.55), 1, accuracy: 1e-9)
        XCTAssertLessThan(animator.localProgress(index: 2, time: 0.55), 1)
    }
}
