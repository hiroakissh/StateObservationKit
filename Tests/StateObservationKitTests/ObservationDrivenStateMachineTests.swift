import Foundation
import XCTest
#if canImport(SwiftUI)
import SwiftUI
#endif
@testable import StateObservationKit
import StateObservationKitTesting

private struct AvailabilityState: Equatable, Sendable {
    enum Phase: Equatable, Sendable {
        case idle
        case running
    }

    var phase: Phase
    var acceptedStarts: Int
}

private enum AvailabilityAction: Equatable, Sendable {
    case start
}

private struct DraftState: Equatable, Sendable {
    var title: String
    var isSaving: Bool
}

private enum DraftAction: Equatable, Sendable {
    case titleChanged(String)
    case saveTapped
}

final class ObservationDrivenStateMachineTests: XCTestCase {
    func testAsyncResultCatchingReturnsSuccess() async {
        let result = await Result<Int, Error>.catching { 42 }

        switch result {
        case .success(let value):
            XCTAssertEqual(value, 42)
        case .failure(let error):
            XCTFail("Expected success, got failure: \(error)")
        }
    }

    func testAsyncResultCatchingReturnsFailure() async {
        let result = await Result<Void, Error>.catching {
            throw SampleAsyncResultError.example
        }

        switch result {
        case .success:
            XCTFail("Expected failure")
        case .failure(let error):
            XCTAssertTrue(error is SampleAsyncResultError)
        }
    }

    func testSendWaitsForCommittedState() async {
        await Self.checkSendWaitsForCommittedState()
    }

    @MainActor
    private static func checkSendWaitsForCommittedState() async {
        let machine = ObservationDrivenStateMachine(initial: "idle") { state, action in
            if action == "start" { state = "running" }
        }

        XCTAssertEqual(machine.state, "idle")
        let committedState = await machine.send("start")
        XCTAssertEqual(committedState, "running")
        XCTAssertEqual(machine.state, "running")
    }

    func testCanSendReturnsFalseWhilePendingAndGuardsQueuedActions() async {
        await Self.checkCanSendReturnsFalseWhilePendingAndGuardsQueuedActions()
    }

    @MainActor
    private static func checkCanSendReturnsFalseWhilePendingAndGuardsQueuedActions() async {
        let machine: ObservationDrivenStateMachine<AvailabilityState, AvailabilityAction> = ObservationDrivenStateMachine(
            initial: AvailabilityState(phase: .idle, acceptedStarts: 0),
            canSend: { state, action in
                switch (state.phase, action) {
                case (.idle, .start):
                    return true
                default:
                    return false
                }
            }
        ) { state, action in
            switch action {
            case .start:
                state.phase = .running
                state.acceptedStarts += 1
            }
        }

        XCTAssertTrue(machine.canSend(.start))

        machine.dispatch(.start)
        XCTAssertFalse(machine.canSend(.start))
        let committedState = await machine.send(.start)

        XCTAssertEqual(
            committedState,
            AvailabilityState(phase: .running, acceptedStarts: 1)
        )
        XCTAssertEqual(machine.state, committedState)
        XCTAssertFalse(machine.canSend(.start))
    }

    func testMockRecordsActionsAndRespectsAvailability() async {
        await Self.checkMockRecordsActionsAndRespectsAvailability()
    }

    @MainActor
    private static func checkMockRecordsActionsAndRespectsAvailability() {
        let mock: ObservationDrivenStateMachineMock<String, String> = ObservationDrivenStateMachineMock(
            initial: "idle",
            canSend: { state, action in
                state == "idle" && action == "start"
            }
        ) { state, action in
            if action == "start" { state = "running" }
        }

        XCTAssertEqual(mock.state, "idle")
        XCTAssertTrue(mock.receivedActions.isEmpty)
        XCTAssertTrue(mock.canSend("start"))

        mock.dispatch("start")
        mock.dispatch("start")

        XCTAssertEqual(mock.state, "running")
        XCTAssertFalse(mock.canSend("start"))
        XCTAssertEqual(mock.receivedActions, ["start", "start"])
    }

    func testDispatchAndSendShareTheSameOrderedQueue() async {
        await Self.checkDispatchAndSendShareTheSameOrderedQueue()
    }

    @MainActor
    private static func checkDispatchAndSendShareTheSameOrderedQueue() async {
        let machine = ObservationDrivenStateMachine(initial: [String]()) { state, action in
            state.append(action)
        }

        machine.dispatch("first")
        let committedState = await machine.send("second")

        XCTAssertEqual(committedState, ["first", "second"])
        XCTAssertEqual(machine.state, ["first", "second"])
    }

    @MainActor
    func testObservationTraceRecorderCapturesOrderedLifecycleAndStateSequence() async {
        let recorder = ObservationTraceRecorder<String, String>()
        let logMessages = MessageRecorder()
        let logger = ObservationTraceLogger { logMessages.record($0) }
        let handlerRecorder = ObservationTraceRecorder<String, String>()
        let machine = ObservationDrivenStateMachine(
            initial: "idle",
            reducer: { state, action in
                if action == "start" {
                    state = "running"
                }
            },
            traceRecorder: recorder,
            logger: logger,
            traceHandler: { event in
                handlerRecorder.record(event)
            }
        )

        let committedState = await machine.send("start")

        XCTAssertEqual(committedState, "running")
        XCTAssertEqual(
            recorder.snapshot.map(\.phase),
            [.enqueued, .started, .committed]
        )
        XCTAssertEqual(recorder.snapshot.map(\.sequence), [1, 2, 3])
        XCTAssertEqual(recorder.acceptedActions, ["start"])
        XCTAssertEqual(recorder.stateSequence, ["idle", "running"])
        XCTAssertEqual(handlerRecorder.snapshot.map(\.phase), recorder.snapshot.map(\.phase))
        XCTAssertEqual(logMessages.snapshot.count, 3)
        XCTAssertEqual(machine.debugSnapshot.state, "running")
        XCTAssertEqual(machine.debugSnapshot.lastAction, "start")
        XCTAssertEqual(machine.debugSnapshot.lastPhase, ObservationTracePhase.committed)
    }

    func testTraceMessageDoesNotIncludeApplicationPayloads() {
        let event = ObservationTraceEvent(
            sequence: 42,
            phase: .committed,
            action: "secret action",
            state: "secret state",
            nextState: "secret next state",
            pendingActionCount: 2
        )

        XCTAssertEqual(event.message, "[42] committed pending=2")
    }

    @MainActor
    func testBoundedRecorderPreservesOrderAndLastEvictedCommit() async {
        let recorder = ObservationTraceRecorder<Int, Int>(capacity: 3)
        let machine = ObservationDrivenStateMachine(
            initial: 0,
            reducer: { state, action in state = action },
            traceRecorder: recorder
        )

        await machine.send(1)
        await machine.send(2)
        await machine.send(3)

        XCTAssertEqual(recorder.snapshot.map(\.sequence), [7, 8, 9])
        XCTAssertEqual(recorder.discardedEventCount, 6)
        XCTAssertEqual(recorder.acceptedActions, [3])
        XCTAssertEqual(recorder.stateSequence, [2, 3])

        recorder.reset()
        XCTAssertTrue(recorder.snapshot.isEmpty)
        XCTAssertEqual(recorder.discardedEventCount, 0)
        XCTAssertTrue(recorder.stateSequence.isEmpty)
    }

    @MainActor
    func testTraceHandlerDispatchPreservesQueueOrder() async {
        let recorder = ObservationTraceRecorder<[String], String>()
        let reference = TraceMachineReference()
        let machine = ObservationDrivenStateMachine(
            initial: [String](),
            reducer: { state, action in state.append(action) },
            traceRecorder: recorder,
            traceHandler: { event in
                if event.phase == .enqueued && event.action == "first" {
                    reference.machine?.dispatch("second")
                }
            }
        )
        reference.machine = machine

        machine.dispatch("first")
        let finalState = await machine.send("third")

        XCTAssertEqual(finalState, ["first", "second", "third"])
        let events = recorder.snapshot
        for phase in [ObservationTracePhase.enqueued, .started, .committed] {
            XCTAssertEqual(events.filter { $0.phase == phase }.map(\.action), ["first", "second", "third"])
        }
    }

    @MainActor
    func testObservationTraceRecordsRejectedActionWithoutStateCommit() async {
        let recorder = ObservationTraceRecorder<String, String>()
        let machine = ObservationDrivenStateMachine(
            initial: "idle",
            canSend: { _, _ in false },
            reducer: { state, _ in
                state = "should-not-commit"
            },
            traceRecorder: recorder
        )

        let resultingState = await machine.send("blocked")

        XCTAssertEqual(resultingState, "idle")
        XCTAssertEqual(machine.state, "idle")
        XCTAssertEqual(
            recorder.snapshot.map(\.phase),
            [.enqueued, .started, .rejected]
        )
        XCTAssertEqual(recorder.acceptedActions, [])
        XCTAssertEqual(recorder.stateSequence, ["idle"])
    }

    #if canImport(SwiftUI)
    func testBindingDispatchesActionAndProjectionDerivesViewState() async {
        await Self.checkBindingDispatchesActionAndProjectionDerivesViewState()
    }

    @MainActor
    private static func checkBindingDispatchesActionAndProjectionDerivesViewState() async {
        let mock: ObservationDrivenStateMachineMock<DraftState, DraftAction> = ObservationDrivenStateMachineMock(
            initial: DraftState(title: "", isSaving: false),
            canSend: { state, action in
                switch action {
                case .titleChanged:
                    return true
                case .saveTapped:
                    return !state.title.isEmpty
                }
            }
        ) { state, action in
            switch action {
            case .titleChanged(let title):
                state.title = title
            case .saveTapped:
                state.isSaving = true
            }
        }

        let titleBinding = mock.binding(\DraftState.title, send: DraftAction.titleChanged)
        XCTAssertEqual(titleBinding.wrappedValue, "")

        titleBinding.wrappedValue = "Ship Q3"
        XCTAssertEqual(mock.state.title, "Ship Q3")

        let viewState = mock.project { state in
            DraftViewState(title: state.title, canSave: mock.canSend(.saveTapped))
        }
        XCTAssertEqual(viewState, DraftViewState(title: "Ship Q3", canSave: true))

        let committedState = await mock.send(.saveTapped)

        XCTAssertEqual(committedState, DraftState(title: "Ship Q3", isSaving: true))
        XCTAssertEqual(mock.state, committedState)
        XCTAssertEqual(
            mock.receivedActions,
            [DraftAction.titleChanged("Ship Q3"), .saveTapped]
        )
    }
    #endif

    #if canImport(SwiftUI) && canImport(Observation)
    func testPlayerScreenModelCanUseMockThroughProtocolBoundary() async {
        await Self.checkPlayerScreenModelCanUseMockThroughProtocolBoundary()
    }

    @MainActor
    private static func checkPlayerScreenModelCanUseMockThroughProtocolBoundary() {
        let machine = ObservationDrivenStateMachineMock<PlayerState, PlayerAction>(
            initial: .idle,
            canSend: { state, action in
                switch (state, action) {
                case (.idle, .play),
                    (.playing, .pause),
                    (.playing, .stop),
                    (.paused, .resume),
                    (.paused, .stop),
                    (.stopped, .play):
                    return true
                default:
                    return false
                }
            }
        ) { state, action in
            switch (state, action) {
            case (.idle, .play):
                state = .playing
            case (.playing, .pause):
                state = .paused
            case (.paused, .resume):
                state = .playing
            case (.playing, .stop), (.paused, .stop):
                state = .stopped
            default:
                break
            }
        }

        let model = PlayerScreenModel(
            machine: machine,
            playerUseCase: NoOpPlayerUseCase()
        )

        model.send(.play)

        XCTAssertEqual(model.state, .playing)
        XCTAssertTrue(model.canSend(.pause))
        XCTAssertEqual(machine.receivedActions, [.play])
    }

    @MainActor
    func testFormSubmissionScreenModelUsesInjectedUseCaseAndCommitsFollowUp() async {
        let useCase = RecordingFormSubmissionUseCase()
        let machine = ObservationDrivenStateMachineMock<FormSubmissionState, FormSubmissionAction>(
            initial: .idle,
            canSend: FormSubmissionExample.canSend,
            reducer: FormSubmissionExample.reduce
        )
        let model = FormSubmissionScreenModel(
            machine: machine,
            environment: FormSubmissionEnvironment(useCase: useCase)
        )
        let draft = FormSubmissionDraft(title: "Hello", body: "World")

        model.send(.start)
        model.send(.titleChanged(draft.title))
        model.send(.bodyChanged(draft.body))
        let finalState = await model.sendAndWait(.submit)

        XCTAssertEqual(finalState, .submitted(draft))
        XCTAssertEqual(model.state, .submitted(draft))
        let submittedDrafts = await useCase.submittedDrafts
        XCTAssertEqual(submittedDrafts, [draft])
    }

    @MainActor
    func testFormSubmissionScreenModelMapsUseCaseFailureToState() async {
        let useCase = RecordingFormSubmissionUseCase(shouldFail: true)
        let model = FormSubmissionScreenModel(
            environment: FormSubmissionEnvironment(useCase: useCase)
        )
        let draft = FormSubmissionDraft(title: "Hello", body: "World")

        _ = await model.sendAndWait(.start)
        _ = await model.sendAndWait(.titleChanged(draft.title))
        _ = await model.sendAndWait(.bodyChanged(draft.body))
        let finalState = await model.sendAndWait(.submit)

        guard case .failed(let submittedDraft, let message) = finalState else {
            return XCTFail("Expected failed form submission state")
        }
        XCTAssertEqual(submittedDraft, draft)
        XCTAssertFalse(message.isEmpty)
    }

    @MainActor
    func testFormSubmissionUsesLatestQueuedEditAndRejectsDuplicateSubmission() async {
        let useCase = RecordingFormSubmissionUseCase()
        let model = FormSubmissionScreenModel(
            environment: FormSubmissionEnvironment(useCase: useCase)
        )
        let draft = FormSubmissionDraft(title: "Updated", body: "World")

        await model.sendAndWait(.start)
        await model.sendAndWait(.titleChanged("Original"))
        await model.sendAndWait(.bodyChanged(draft.body))
        model.send(.titleChanged(draft.title))
        let finalState = await model.sendAndWait(.submit)
        await model.sendAndWait(.submit)

        XCTAssertEqual(finalState, .submitted(draft))
        let submittedDrafts = await useCase.submittedDrafts
        XCTAssertEqual(submittedDrafts, [draft])
    }

    @MainActor
    func testTimerExampleKeepsTickerInSyncWithAcceptedState() async {
        let model = TimerExampleScreenModel(duration: 3)

        await model.send(.resume)
        XCTAssertNil(model.timerTask)

        await model.send(.start(duration: 3))
        let originalTicker = model.timerTask
        XCTAssertNotNil(originalTicker)
        await model.send(.start(duration: 3))
        XCTAssertEqual(originalTicker?.isCancelled, false)

        await model.send(.pause)
        XCTAssertEqual(originalTicker?.isCancelled, true)
        XCTAssertNil(model.timerTask)
        await model.send(.start(duration: 3))
        XCTAssertNil(model.timerTask)

        await model.send(.resume)
        XCTAssertNotNil(model.timerTask)
        await model.send(.reset)
        XCTAssertNil(model.timerTask)
    }

    @MainActor
    func testTimerExampleRecordsCommittedStateSequenceWithoutWaitingForTicker() async {
        let model = TimerExampleScreenModel(duration: 3)

        let started = await model.send(.start(duration: 3))
        let firstTick = await model.send(.tick)
        let secondTick = await model.send(.tick)
        let completed = await model.send(.tick)

        XCTAssertEqual(started, .running(remainingSeconds: 3))
        XCTAssertEqual(firstTick, .running(remainingSeconds: 2))
        XCTAssertEqual(secondTick, .running(remainingSeconds: 1))
        XCTAssertEqual(completed, .completed)
        XCTAssertEqual(
            model.traceRecorder.stateSequence,
            [
                .idle,
                .running(remainingSeconds: 3),
                .running(remainingSeconds: 2),
                .running(remainingSeconds: 1),
                .completed
            ]
        )
    }
    #endif
}

@MainActor
private final class TraceMachineReference {
    weak var machine: ObservationDrivenStateMachine<[String], String>?
}

private enum SampleAsyncResultError: Error {
    case example
}

private final class MessageRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var messages: [String] = []

    func record(_ message: String) {
        lock.lock()
        defer { lock.unlock() }
        messages.append(message)
    }

    var snapshot: [String] {
        lock.lock()
        defer { lock.unlock() }
        return messages
    }
}

#if canImport(SwiftUI)
private struct DraftViewState: Equatable {
    let title: String
    let canSave: Bool
}
#endif

#if canImport(SwiftUI) && canImport(Observation)
private actor NoOpPlayerUseCase: PlayerUseCaseProtocol {
    func play() async throws {}
    func pause() async throws {}
    func resume() async throws {}
    func stop() async throws {}
}

private actor RecordingFormSubmissionUseCase: FormSubmissionUseCaseProtocol {
    private let shouldFail: Bool
    private(set) var submittedDrafts: [FormSubmissionDraft] = []

    init(shouldFail: Bool = false) {
        self.shouldFail = shouldFail
    }

    func submit(_ draft: FormSubmissionDraft) async throws {
        submittedDrafts.append(draft)
        if shouldFail {
            throw SampleAsyncResultError.example
        }
    }
}
#endif
