import XCTest
@testable import LeKinetype

/// Project persistence, multi-title management, and undo/redo.
@MainActor
final class WorkflowTests: XCTestCase {

    func testProjectRoundTrips() throws {
        var p = TitleProject.starter
        p.titles.append(TitleDoc(name: "Deux", document: KinetypeDocument(text: "X")))
        let back = try TitleProject.decoded(from: p.encoded())
        XCTAssertEqual(back, p)
    }

    func testEmptyProjectDecodesToStarter() throws {
        let json = #"{"version":1,"titles":[]}"#
        let back = try TitleProject.decoded(from: Data(json.utf8))
        XCTAssertEqual(back.titles.count, 1)   // never a title-less project
    }

    func testAddDuplicateDelete() {
        let m = EditorModel()
        XCTAssertEqual(m.titles.count, 1)

        m.addTitle()
        XCTAssertEqual(m.titles.count, 2)
        XCTAssertEqual(m.activeTitleID, m.titles.last?.id)

        m.duplicateActiveTitle()
        XCTAssertEqual(m.titles.count, 3)
        XCTAssertTrue(m.activeTitle?.name.contains("copie") ?? false)

        let id = m.activeTitleID
        m.deleteTitle(id)
        XCTAssertEqual(m.titles.count, 2)
        XCTAssertNotEqual(m.activeTitleID, id)

        // Cannot delete the last remaining title.
        m.deleteTitle(m.titles[0].id)
        m.deleteTitle(m.titles[0].id)
        XCTAssertEqual(m.titles.count, 1)
    }

    func testEditsAreIsolatedPerTitle() {
        let m = EditorModel()
        m.document.text = "UN"
        m.addTitle()
        m.document.text = "DEUX"
        XCTAssertEqual(m.titles.count, 2)
        XCTAssertEqual(m.titles[0].document.text, "UN")
        XCTAssertEqual(m.titles[1].document.text, "DEUX")
    }

    func testUndoRedoRevertsEdit() {
        let m = EditorModel()
        let before = m.document.text
        m.document.text = "CHANGÉ"
        XCTAssertEqual(m.document.text, "CHANGÉ")

        m.undo()
        XCTAssertEqual(m.document.text, before)

        m.redo()
        XCTAssertEqual(m.document.text, "CHANGÉ")
    }

    func testSafeName() {
        XCTAssertEqual(EditorModel.safeName("A/B:C", index: 0), "01_A-B-C")
        XCTAssertTrue(EditorModel.safeName("", index: 4).hasPrefix("05_"))
    }
}
