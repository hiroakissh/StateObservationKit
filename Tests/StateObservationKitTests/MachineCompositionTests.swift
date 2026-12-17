import StateObservationKit
import XCTest

final class MachineCompositionTests: XCTestCase {
    @MainActor
    func testOwnerRoutesTypedOutputAcrossFeaturesAndObservesClosedDestination() async {
        let journal = Machine(definition: Journal(), initial: [])
        let journalSession = journal.session()
        var counterSession: MachineSession<Counter>?
        var deliveries: [Delivery] = []
        let counter = Machine(definition: Counter(), initial: 0) { output in
            switch output {
            case .reported(let value):
                let receipt = journalSession.send(.record(value))
                deliveries.append(Delivery(publishedState: counterSession?.state, receipt: receipt))
            }
        }
        let session = counter.session()
        counterSession = session

        XCTAssertTrue(session.canSend(.incrementAndReport))
        XCTAssertTrue(deliveries.isEmpty)
        XCTAssertEqual(journal.state, [])

        XCTAssertEqual(session.send(.incrementAndReport), .committed)
        XCTAssertEqual(session.send(.report), .stayed)
        XCTAssertEqual(session.state, 1)
        XCTAssertEqual(journal.state, [1, 1])
        XCTAssertEqual(
            deliveries,
            [
                Delivery(publishedState: 1, receipt: .committed),
                Delivery(publishedState: 1, receipt: .committed)
            ])

        XCTAssertTrue(journal.close())
        XCTAssertEqual(session.send(.incrementAndReport), .committed)
        XCTAssertEqual(session.state, 2)
        XCTAssertEqual(journal.state, [1, 1])
        XCTAssertEqual(deliveries.last, Delivery(publishedState: 2, receipt: .closed))

        XCTAssertTrue(counter.close())
        XCTAssertEqual(session.send(.report), .closed)
        XCTAssertEqual(deliveries.count, 3)
    }
}

private struct Delivery: Equatable {
    let publishedState: Int?
    let receipt: MachineReceipt<Never>
}

private struct Counter: MachineDefinition {
    enum Intent: Sendable {
        case incrementAndReport
        case report
    }

    enum Output: Sendable {
        case reported(Int)
    }

    func transition(
        from state: Int,
        on input: MachineInput<Intent, Never>
    ) -> MachineDecision<Int, Never, Never, Output> {
        switch input {
        case .intent(.incrementAndReport):
            let next = state + 1
            return .commit(next, output: .reported(next))
        case .intent(.report):
            return .stay(output: .reported(state))
        }
    }
}

private struct Journal: MachineDefinition {
    enum Intent: Sendable {
        case record(Int)
    }

    func transition(
        from state: [Int],
        on input: MachineInput<Intent, Never>
    ) -> MachineDecision<[Int], Never, Never, Never> {
        switch input {
        case .intent(.record(let value)):
            .commit(state + [value])
        }
    }
}
