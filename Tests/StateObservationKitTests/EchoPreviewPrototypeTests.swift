import StateObservationKit
import StateObservationKitTesting
import XCTest

/// Exercises the package boundary with synthetic preview, save, export, and suggestion inputs.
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

    @MainActor
    func testSwitchingAssetsKeepsNewPreviewWhenOlderResultArrivesLast() async {
        let first = AsyncStream<PreviewDefinition.Event>.makeStream()
        let second = AsyncStream<PreviewDefinition.Event>.makeStream()
        let reselected = AsyncStream<PreviewDefinition.Event>.makeStream()
        defer {
            first.continuation.finish()
            second.continuation.finish()
            reselected.continuation.finish()
        }
        let secondApplied = expectation(description: "the second selection applies its preview")
        let reselectionApplied = expectation(description: "the reselected asset applies its new preview")
        let oldArrived = expectation(description: "the old result is processed last")
        let firstSelection = PreviewRequest(asset: 1, generation: 1)
        let secondSelection = PreviewRequest(asset: 2, generation: 2)
        let latestSelection = PreviewRequest(asset: 1, generation: 3)
        var effectOutcomes: [MachineTraceRecord.Outcome] = []
        let owner = Machine(
            definition: PreviewDefinition(), initial: .init(),
            effects: .init(limits: .init(running: 2, waiting: 0)) { effect in
                switch effect {
                case .load(let request) where request == firstSelection:
                    var incoming = first.stream.makeAsyncIterator()
                    return await incoming.next()
                case .load(let request) where request == secondSelection:
                    var incoming = second.stream.makeAsyncIterator()
                    return await incoming.next()
                case .load(let request) where request == latestSelection:
                    var incoming = reselected.stream.makeAsyncIterator()
                    return await incoming.next()
                case .load, .save, .export, .suggest:
                    return nil
                }
            },
            trace: .init(label: 7) { event in
                if event.cause != nil { effectOutcomes.append(event.outcome) }
                switch event.cause {
                case 1: oldArrived.fulfill()
                case 2: secondApplied.fulfill()
                case 4: reselectionApplied.fulfill()
                case nil, .some: break
                }
            }
        )
        let editor = owner.session()
        let inspector = owner.session()

        XCTAssertEqual(editor.send(.select(1)), .committed)
        XCTAssertEqual(editor.send(.select(2)), .committed)
        second.continuation.yield(.loaded(secondSelection, "preview B"))
        guard await XCTWaiter.fulfillment(of: [secondApplied], timeout: 5) == .completed else {
            owner.close()
            return XCTFail("Preview B did not arrive while the first load was pending")
        }
        XCTAssertEqual(inspector.state?.preview, "preview B")

        XCTAssertEqual(editor.send(.select(1)), .committed)
        reselected.continuation.yield(.loaded(latestSelection, "new preview A"))
        guard await XCTWaiter.fulfillment(of: [reselectionApplied], timeout: 5) == .completed else {
            owner.close()
            return XCTFail("The reselected asset did not apply its newer preview")
        }
        XCTAssertEqual(inspector.state?.preview, "new preview A")

        first.continuation.yield(.loaded(firstSelection, "old preview A"))
        guard await XCTWaiter.fulfillment(of: [oldArrived], timeout: 5) == .completed else {
            owner.close()
            return XCTFail("The pending first result did not reach the transition")
        }
        XCTAssertEqual(inspector.state?.selection, latestSelection)
        XCTAssertEqual(inspector.state?.preview, "new preview A")
        XCTAssertEqual(effectOutcomes, [.committed, .committed, .stayed])
    }

}

private struct PreviewRequest: Equatable, Sendable {
    let asset: Int
    let generation: Int
}

private struct PreviewDefinition: MachineDefinition {
    struct State: Equatable, Sendable {
        var draft = ""
        var past: [String] = []
        var future: [String] = []
        var last: Event?
        var candidate: String?
        var selection: PreviewRequest?
        var preview: String?
    }
    enum Intent: Sendable { case edit(String), undo, redo, save, export, suggest, select(Int) }
    enum Effect: Sendable { case save(String), export(String), suggest, load(PreviewRequest) }
    enum Event: Equatable, Sendable { case saved, saveFailed, exported, candidate(String), loaded(PreviewRequest, String) }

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
        case .intent(.select(let id)):
            let request = PreviewRequest(asset: id, generation: (state.selection?.generation ?? 0) + 1)
            next.selection = request
            next.preview = nil
            return .commit(next, effect: .load(request))
        case .event(.loaded(let request, let preview)):
            guard state.selection == request else { return .stay() }
            next.preview = preview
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
        case .load(let request):
            return .loaded(request, "synthetic preview")
        }
    }
}
