#if canImport(SwiftUI) && canImport(Observation)
import StateObservationKitTesting
import XCTest

@testable import StateObservationKitTimerExample

final class ExampleTests: XCTestCase {
    func testTimerDefinitionHandlesPauseResumeResetAndCompletion() {
        let definition = TimerDefinition()
        guard
            case .commit(.running(2), effect: .tick, output: nil) = definition.transition(
                from: .idle, on: .intent(.start(2))
            )
        else { return XCTFail("Starting schedules a tick") }
        guard
            case .commit(.paused(2), effect: .cancel, output: nil) = definition.transition(
                from: .running(2), on: .intent(.pause)
            )
        else { return XCTFail("Pausing cancels the tick") }
        guard case .reject(.unavailable) = definition.transition(from: .paused(2), on: .event(.elapsed))
        else { return XCTFail("A paused timer rejects elapsed events") }
        guard
            case .commit(.running(2), effect: .tick, output: nil) = definition.transition(
                from: .paused(2), on: .intent(.resume)
            )
        else { return XCTFail("Resuming schedules a tick") }
        guard
            case .commit(.idle, effect: .cancel, output: nil) = definition.transition(
                from: .running(2), on: .intent(.reset)
            )
        else { return XCTFail("Resetting cancels the tick") }
        guard
            case .commit(.completed, effect: nil, output: nil) = definition.transition(
                from: .running(1), on: .event(.elapsed)
            )
        else { return XCTFail("Finishing leaves no tick scheduled") }
    }

    @MainActor
    func testFormSendsTheEditedDraftToTheInjectedService() async {
        let service = RecordingSubmissionService()
        let machine = FormSubmissionView.makeOwner(service: service)
        let test = TestMachine(machine: machine)

        XCTAssertEqual(test.send(.submit).receipt, .rejected(.incomplete))
        XCTAssertEqual(test.send(.changeTitle("Example")).after.draft.title, "Example")
        XCTAssertEqual(test.send(.changeBody("Draft")).after.draft.body, "Draft")
        XCTAssertEqual(test.send(.submit).after.phase, .submitting)
        await test.waitForEffects()
        XCTAssertEqual(machine.state.phase, .submitted)
        let submissions = await service.submissions
        XCTAssertEqual(submissions, [Draft(title: "Example", body: "Draft")])

        XCTAssertEqual(test.send(.reset).after.phase, .editing)
        XCTAssertEqual(machine.state.draft, Draft())
    }

    @MainActor
    func testFormFailurePreservesDraftForRetry() async {
        let machine = FormSubmissionView.makeOwner(service: RefusingSubmissionService())
        let test = TestMachine(machine: machine)

        test.send(.changeTitle("Example"))
        test.send(.changeBody("Draft"))
        test.send(.submit)
        await test.waitForEffects()
        XCTAssertEqual(machine.state.phase, .failed)
        XCTAssertEqual(machine.state.draft, Draft(title: "Example", body: "Draft"))
        XCTAssertTrue(machine.canSend(.submit))
    }
}

private actor RecordingSubmissionService: SubmissionService {
    private(set) var submissions: [Draft] = []

    func submit(_ draft: Draft) {
        submissions.append(draft)
    }
}

private struct RefusingSubmissionService: SubmissionService {
    struct Failure: Error {}

    func submit(_ draft: Draft) throws { throw Failure() }
}
#endif
