import XCTest
@testable import StateObservationKit

private final class Gate: Sendable {
    let entered = AsyncStream<Void>.makeStream()
    let resume = AsyncStream<Void>.makeStream()

    func pause() async {
        entered.continuation.finish()
        // A non-cooperative effect may return normally even after cancellation.
        await Task { [resume] in
            for await _ in resume.stream {}
        }.value
    }

    func waitForEntry() async {
        for await _ in entered.stream {}
    }

    func open() { resume.continuation.finish() }
}

private enum Step: TransitionType {
    @TaskLocal static var gate: Gate?
    enum State: StateType { case idle, running, done, stopped }
    enum Action: ActionType { case start, finish, stop }
    case start, finish, interrupt, stop

    var from: State {
        switch self {
        case .start, .interrupt: return .idle
        case .finish: return .running
        case .stop: return .done
        }
    }

    var action: Action {
        switch self {
        case .start: return .start
        case .finish: return .finish
        case .interrupt, .stop: return .stop
        }
    }

    var to: State {
        switch self {
        case .start: return .running
        case .finish: return .done
        case .stop, .interrupt: return .stopped
        }
    }

    var effect: (@Sendable () async throws -> Action?)? {
        guard self == .start else { return nil }
        return {
            await Step.gate?.pause()
            return .finish
        }
    }
}

final class DispatchConcurrencyTests: XCTestCase {
    func testInterruptWaitsForFollowUp() async throws {
        let gate = Gate()
        let recorder = TransitionRecorder<Step>()
        let machine = TransitionDrivenStateMachine(initial: .idle, transitionRecorder: recorder)
        let first = Task { try await Step.$gate.withValue(gate) { try await machine.dispatch(.start) } }
        await gate.waitForEntry()
        let second = Task { try await machine.dispatch(.stop) }
        while await machine.waitingCount == 0 && recorder.snapshot.isEmpty {
            await Task.yield()
        }
        XCTAssertTrue(recorder.snapshot.isEmpty)
        gate.open()
        try await first.value
        try await second.value
        XCTAssertEqual(recorder.transitions, [.start, .finish, .stop])
        XCTAssertEqual(recorder.stateSequence, [.idle, .running, .done, .stopped])
    }

    func testCancellationBeforeCommit() async throws {
        let gate = Gate()
        let machine = TransitionDrivenStateMachine<Step>(initial: .idle)
        let first = Task { try await Step.$gate.withValue(gate) { try await machine.dispatch(.start) } }
        await gate.waitForEntry()
        first.cancel()
        gate.open()
        do {
            try await first.value
            XCTFail("Cancelled effect committed")
        } catch is CancellationError {}
        let state = await machine.state
        XCTAssertEqual(state, .idle)
        try await machine.dispatch(.stop)
    }

    func testCancellationBetweenCommitsPreservesFirstTransition() async throws {
        let recorder = TransitionRecorder<Step>()
        let machine = TransitionDrivenStateMachine<Step>(
            initial: .idle,
            hook: { state in
                if state == .running {
                    withUnsafeCurrentTask { $0?.cancel() }
                }
            },
            transitionRecorder: recorder
        )
        let task = Task { try await machine.dispatch(.start) }
        do {
            try await task.value
            XCTFail("Follow-up ignored cancellation")
        } catch is CancellationError {}
        XCTAssertEqual(recorder.transitions, [.start])
        try await machine.dispatch(.finish)
        XCTAssertEqual(recorder.stateSequence, [.idle, .running, .done])
    }

    func testCancelledWaiterDoesNotBlockSuccessor() async throws {
        let gate = Gate()
        let machine = TransitionDrivenStateMachine<Step>(initial: .idle)
        let first = Task { try await Step.$gate.withValue(gate) { try await machine.dispatch(.start) } }
        await gate.waitForEntry()
        let cancelled = Task { try await machine.dispatch(.stop) }
        while await machine.waitingCount < 1 { await Task.yield() }
        let last = Task { try await machine.dispatch(.stop) }
        while await machine.waitingCount < 2 { await Task.yield() }
        cancelled.cancel()
        do {
            try await cancelled.value
            XCTFail("Cancelled waiter ran")
        } catch is CancellationError {}
        gate.open()
        try await first.value
        try await last.value
        let state = await machine.state
        XCTAssertEqual(state, .stopped)
    }

    func testObservationCancellationPreservesAcceptedWork() async {
        await Self.checkObservationCancellationPreservesAcceptedWork()
    }

    @MainActor
    private static func checkObservationCancellationPreservesAcceptedWork() async {
        let gate = Gate()
        let machine = ObservationDrivenStateMachine<String, String>(initial: "") { state, action in
            if action == "a" { await gate.pause() }
            state += action
        }
        let sender = Task { await machine.send("a") }
        await gate.waitForEntry()
        sender.cancel()
        machine.dispatch("b")
        XCTAssertFalse(machine.canSend("c"))
        XCTAssertEqual(machine.state, "")
        gate.open()
        let first = await sender.value
        let last = await machine.send("c")
        XCTAssertEqual(first, "a")
        XCTAssertEqual(last, "abc")
        XCTAssertTrue(machine.canSend("d"))
    }

    func testDispatchDoesNotRetainObservationMachine() async {
        await Self.checkDispatchDoesNotRetainObservationMachine()
    }

    @MainActor
    private static func checkDispatchDoesNotRetainObservationMachine() async {
        let gate = Gate()
        let finished = AsyncStream<Void>.makeStream()
        var machine: ObservationDrivenStateMachine<Int, Int>? = ObservationDrivenStateMachine(initial: 0) { state, action in
            await gate.pause()
            state += action
            finished.continuation.finish()
        }
        let reference = { [weak machine] in machine }
        machine?.dispatch(1)
        await gate.waitForEntry()
        machine = nil
        XCTAssertNil(reference())
        gate.open()
        for await _ in finished.stream {}
    }
}
