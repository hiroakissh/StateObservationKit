import Foundation
#if canImport(Observation)
import Observation
#endif
import StateObservationKit
import XCTest

final class MachineRuntimeTests: XCTestCase {
    @MainActor
    func testOutputSeesCommittedStateAndCannotReenterSameMachine() async {
        var session: MachineSession<Spec>?
        var states: [Int?] = []
        var receipts: [MachineReceipt<Spec.Rejection>?] = []
        var availability: [Bool?] = []
        let owner = Machine(definition: Spec(), initial: 0) { _ in
            states.append(session?.state)
            receipts.append(session?.send(.increment))
            availability.append(session?.canSend(.increment))
        }
        session = owner.session()

        XCTAssertEqual(owner.send(.incrementAndNotify), .committed)
        XCTAssertEqual(states, [1])
        XCTAssertEqual(receipts, [.reentrant])
        XCTAssertEqual(availability, [false])
        XCTAssertEqual(owner.state, 1)
    }

    @MainActor
    func testRejectAndUnavailableWorkDoNotMutateState() async {
        let owner = Machine(definition: Spec(), initial: 2)

        XCTAssertFalse(owner.canSend(.incrementAndNotify))
        XCTAssertEqual(owner.send(.incrementAndNotify), .outputUnavailable)
        XCTAssertEqual(owner.send(.effect), .effectUnavailable)
        XCTAssertEqual(owner.send(.invalid), .rejected(.invalid))
        XCTAssertEqual(owner.state, 2)
        XCTAssertTrue(owner.canSend(.increment))
        XCTAssertEqual(owner.state, 2)
    }

    #if canImport(Observation)
    @MainActor
    func testObservationNotifiesCommitAndExplicitCloseButNotRejectedInput() async {
        let owner = Machine(definition: Spec(), initial: 0)
        let session = owner.session()
        let changes = ChangeProbe()
        withObservationTracking {
            _ = session.state
        } onChange: {
            changes.record()
        }

        XCTAssertEqual(session.send(.invalid), .rejected(.invalid))
        XCTAssertEqual(changes.count, 0)
        XCTAssertEqual(session.send(.increment), .committed)
        XCTAssertEqual(changes.count, 1)

        withObservationTracking {
            _ = session.isClosed
        } onChange: {
            changes.record()
        }
        XCTAssertTrue(owner.close())
        XCTAssertEqual(changes.count, 2)
    }
    #endif

    @MainActor
    func testSessionDoesNotRetainReleasedOwnerAndRejectsFurtherInput() async {
        var owner: Machine<Spec>? = Machine(definition: Spec(), initial: 3)
        guard let session = owner?.session() else {
            return XCTFail("Expected a session from a live owner")
        }
        XCTAssertEqual(session.state, 3)
        XCTAssertTrue(session.canSend(.increment))

        owner = nil

        XCTAssertNil(session.state)
        XCTAssertTrue(session.isClosed)
        XCTAssertFalse(session.canSend(.increment))
        XCTAssertEqual(session.send(.increment), .closed)
    }

    @MainActor
    func testIndependentOwnersAndSharedSessionsAndExplicitClose() async {
        let ownerA = Machine(definition: Spec(), initial: 0)
        let ownerB = Machine(definition: Spec(), initial: 0)
        var screenA: MachineSession<Spec>? = ownerA.session()
        let secondScreenA = ownerA.session()
        let screenB = ownerB.session()

        XCTAssertEqual(screenA?.send(.increment), .committed)
        XCTAssertEqual(secondScreenA.state, 1)
        XCTAssertEqual(screenB.state, 0)
        screenA = nil

        XCTAssertEqual(secondScreenA.send(.increment), .committed)
        XCTAssertTrue(ownerA.close())
        XCTAssertTrue(secondScreenA.isClosed)
        XCTAssertFalse(secondScreenA.canSend(.increment))
        XCTAssertEqual(secondScreenA.send(.increment), .closed)
        XCTAssertEqual(secondScreenA.state, 2)
        XCTAssertEqual(screenB.send(.increment), .committed)
        XCTAssertEqual(screenB.state, 1)
    }
}

private struct Spec: MachineDefinition {
    enum Intent: Sendable { case increment, incrementAndNotify, invalid, effect }
    enum Effect: Sendable { case run }
    enum Rejection: Sendable, Equatable { case invalid }
    enum Output: Sendable { case updated }

    func transition(
        from state: Int,
        on input: MachineInput<Intent, Never>
    ) -> MachineDecision<Int, Effect, Rejection, Output> {
        switch input {
        case .intent(.increment):
            .commit(state + 1)
        case .intent(.incrementAndNotify):
            .commit(state + 1, output: .updated)
        case .intent(.invalid):
            .reject(.invalid)
        case .intent(.effect):
            .commit(state + 1, effect: .run)
        }
    }
}

#if canImport(Observation)
private final class ChangeProbe: @unchecked Sendable {
    private let lock = NSLock()
    private var changes = 0

    var count: Int {
        lock.withLock { changes }
    }

    func record() {
        lock.withLock { changes += 1 }
    }
}
#endif
