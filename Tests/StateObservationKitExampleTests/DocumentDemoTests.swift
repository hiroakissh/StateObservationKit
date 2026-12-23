#if canImport(Observation)
import Foundation
import StateObservationKitTesting
import XCTest
@testable import StateObservationKitTimerExample

final class DocumentDemoTests: XCTestCase {
    @MainActor
    func testReopenUndoRedoAndExportAcrossScreens() async throws {
        let workspace = DocumentWorkspace()
        defer { try? FileManager.default.removeItem(at: workspace.files.directory) }
        let old = workspace.owner
        let editor = old.session()
        XCTAssertEqual(editor.send(.edit("A")), .committed)
        XCTAssertEqual(editor.send(.edit("Aβ")), .committed)
        XCTAssertEqual(editor.send(.save), .committed)
        XCTAssertFalse(editor.canSend(.export))
        let saved = await TestMachine(machine: old).waitForEffects(until: .now.advanced(by: .seconds(5)))
        XCTAssertEqual(saved, .idle)
        XCTAssertEqual(editor.state?.status, .saved)
        editor.send(.edit("discard me"))
        await workspace.reopen()
        XCTAssertFalse(workspace.owner === old)
        XCTAssertTrue(old.isClosed)
        XCTAssertEqual(editor.send(.edit("late")), .closed)
        let current = workspace.owner.session()
        let inspector = workspace.owner.session()
        XCTAssertEqual(inspector.state?.document.text, "Aβ")
        XCTAssertEqual(current.send(.undo), .committed)
        XCTAssertEqual(inspector.state?.document.text, "A")
        XCTAssertEqual(current.send(.redo), .committed)
        XCTAssertEqual(inspector.state?.document.text, "Aβ")
        current.send(.edit("Aβ 🎨"))
        XCTAssertEqual(inspector.send(.export), .committed)
        let exported = await TestMachine(machine: workspace.owner).waitForEffects(until: .now.advanced(by: .seconds(5)))
        XCTAssertEqual(exported, .idle)
        XCTAssertEqual(current.state?.status, .exported)
        XCTAssertEqual(try Data(contentsOf: workspace.files.exportURL), Data("Aβ 🎨".utf8))
        let original = try await workspace.files.read()
        XCTAssertEqual(original.text, "Aβ")
    }

    @MainActor
    func testWriteFailurePreservesDraftAndReleasesAdmission() async throws {
        let workspace = DocumentWorkspace()
        let path = workspace.files.directory
        try Data().write(to: path, options: .withoutOverwriting)
        defer { try? FileManager.default.removeItem(at: path) }
        let editor = workspace.owner.session()
        editor.send(.edit("retry"))
        XCTAssertEqual(editor.send(.save), .committed)
        let result = await TestMachine(machine: workspace.owner).waitForEffects(until: .now.advanced(by: .seconds(5)))
        XCTAssertEqual(result, .idle)
        XCTAssertEqual(editor.state?.status, .failed)
        XCTAssertEqual(editor.state?.document.text, "retry")
        XCTAssertTrue(editor.canSend(.save))
    }

    @MainActor
    func testMissingFileKeepsCurrentOwner() async {
        let workspace = DocumentWorkspace()
        let editor = workspace.owner.session()
        editor.send(.edit("unsaved"))
        await workspace.reopen()
        XCTAssertTrue(workspace.readFailed)
        XCTAssertFalse(editor.isClosed)
        XCTAssertEqual(editor.state?.document.text, "unsaved")
    }
}
#endif
