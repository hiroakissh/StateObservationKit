import StateObservationKit
import StateObservationKitTesting
import XCTest

/// Uses synthetic content to verify the package boundary. This fixture does not import ÉCHO.
final class EchoPreviewPrototypeTests: XCTestCase {
    @MainActor
    func testPreviewEditingPersistenceFailureExportAndCandidateAcrossConsumers() async {
        let service = PreviewService()
        let owner = Machine(
            definition: PreviewDefinition(), initial: .init(),
            effects: .init(limits: .init(running: 1, waiting: 1), run: { await service.run($0) })
        )
        let editor = owner.session()
        let inspector = owner.session()
        let test = TestMachine(machine: owner)

        editor.send(.edit("first"))
        editor.send(.edit("second"))
        editor.send(.undo)
        XCTAssertEqual(inspector.state?.draft, "first")
        editor.send(.redo)
        XCTAssertEqual(inspector.state?.draft, "second")

        editor.send(.save)
        await test.waitForEffects()
        XCTAssertEqual(inspector.state?.last, .saved)

        editor.send(.edit(""))
        editor.send(.save)
        await test.waitForEffects()
        XCTAssertEqual(inspector.state?.last, .saveFailed)
        XCTAssertEqual(inspector.state?.draft, "")

        editor.send(.undo)
        inspector.send(.export)
        await test.waitForEffects()
        XCTAssertEqual(editor.state?.last, .exported)

        inspector.send(.suggest)
        await test.waitForEffects()
        XCTAssertEqual(editor.state?.candidate, "synthetic candidate")
        let saved = await service.saved
        XCTAssertEqual(saved, ["second"])
    }
}

private struct PreviewDefinition: MachineDefinition {
    struct State: Equatable, Sendable {
        var draft = ""
        var past: [String] = []
        var future: [String] = []
        var last: Event?
        var candidate: String?
    }
    enum Intent: Sendable { case edit(String), undo, redo, save, export, suggest }
    enum Effect: Sendable { case save(String), export(String), suggest }
    enum Event: Equatable, Sendable { case saved, saveFailed, exported, candidate(String) }

    func transition(
        from state: State,
        on input: MachineInput<Intent, Event>
    ) -> MachineDecision<State, Effect, Never, Never> {
        var next = state
        switch input {
        case .intent(.edit(let value)):
            next.past.append(state.draft)
            next.draft = value
            next.future.removeAll()
        case .intent(.undo):
            guard let value = next.past.popLast() else { return .stay() }
            next.future.append(state.draft)
            next.draft = value
        case .intent(.redo):
            guard let value = next.future.popLast() else { return .stay() }
            next.past.append(state.draft)
            next.draft = value
        case .intent(.save):
            return .stay(effect: .save(state.draft))
        case .intent(.export):
            return .stay(effect: .export(state.draft))
        case .intent(.suggest):
            return .stay(effect: .suggest)
        case .event(.candidate(let candidate)):
            next.candidate = candidate
        case .event(.saved), .event(.saveFailed), .event(.exported):
            if case .event(let event) = input { next.last = event }
        }
        return .commit(next)
    }
}

private actor PreviewService {
    private(set) var saved: [String] = []

    func run(_ effect: PreviewDefinition.Effect) -> PreviewDefinition.Event {
        switch effect {
        case .save(let text):
            guard !text.isEmpty else { return .saveFailed }
            saved.append(text)
            return .saved
        case .export:
            return .exported
        case .suggest:
            return .candidate("synthetic candidate")
        }
    }
}
