import XCTest
@testable import LeKinetype

final class FCPXMLTests: XCTestCase {

    private func makeDoc() -> KinetypeDocument {
        var doc = KinetypeDocument()
        doc.text = "Café & Cie <2026>"
        doc.style.fontName = "Helvetica Neue"
        doc.style.fontSize = 90
        doc.fps = 30
        doc.preset = AnimationPreset(name: "Montée", kind: .rise,
                                     granularity: .character,
                                     elementDuration: 0.5, stagger: 0.03)
        return doc
    }

    func testProducesWellFormedXML() throws {
        let xml = FCPXMLExporter(document: makeDoc()).xmlString()
        let data = xml.data(using: .utf8)!
        // XMLParser validates well-formedness (entities, nesting, quoting).
        let parser = XMLParser(data: data)
        let delegate = CountingDelegate()
        parser.delegate = delegate
        XCTAssertTrue(parser.parse(), "FCPXML is not well-formed XML: \(String(describing: parser.parserError))")
    }

    func testContainsRequiredStructure() {
        let xml = FCPXMLExporter(document: makeDoc()).xmlString()
        for token in ["<fcpxml version=\"1.11\">", "<resources>", "<format ",
                      "<effect ", "<library>", "<event ", "<project ",
                      "<sequence ", "<spine>", "<title ", "<keyframeAnimation>",
                      "<param name=\"Opacity\"", "<param name=\"Position\"",
                      "<param name=\"Scale\"", "<text-style-def"] {
            XCTAssertTrue(xml.contains(token), "FCPXML missing \(token)")
        }
    }

    func testEscapesSpecialCharacters() {
        let xml = FCPXMLExporter(document: makeDoc()).xmlString()
        // The ampersand and angle brackets from the text must be escaped.
        XCTAssertTrue(xml.contains("Caf&#233;") || xml.contains("Café"))
        XCTAssertTrue(xml.contains("&amp;"), "ampersand not escaped")
        XCTAssertTrue(xml.contains("&lt;2026&gt;"), "angle brackets not escaped")
        XCTAssertFalse(xml.contains("& Cie"), "raw ampersand leaked")
    }

    func testKeyframesSpanTheClip() {
        let exporter = FCPXMLExporter(document: makeDoc())
        let times = exporter.sampleTimes()
        XCTAssertEqual(times.first!, 0, accuracy: 1e-9)
        XCTAssertEqual(times.last!, makeDoc().clipDuration, accuracy: 1e-6)
        XCTAssertGreaterThan(times.count, 2)
    }

    func testOpacityRisesOverTime() {
        // The aggregate opacity at t=0 should be ~0 and near 1 at the end.
        let exporter = FCPXMLExporter(document: makeDoc())
        let start = exporter.aggregateState(at: 0).opacity
        let end = exporter.aggregateState(at: makeDoc().animationDuration).opacity
        XCTAssertLessThan(start, 0.2)
        XCTAssertGreaterThan(end, 0.8)
    }

    func testWriteToDisk() throws {
        let doc = makeDoc()
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("kinetype-test-\(UUID().uuidString).fcpxml")
        try FCPXMLExporter(document: doc).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let roundTrip = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(roundTrip.contains("<fcpxml"))
    }
}

/// Minimal delegate; XMLParser.parse() returning true is the assertion.
private final class CountingDelegate: NSObject, XMLParserDelegate {}
