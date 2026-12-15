import StateObservationKit
import StateObservationKitTesting
import XCTest

final class TestMachineTests: XCTestCase {
    @MainActor
    func testWrapperReadsTheOwnedProductionMachineAcrossAcceptRejectAndClose() async {
        let production = Machine(definition: Counter(), initial: 0)
        let harness = TestMachine(machine: production)
        let viewSession = production.session()

        let start = harness.send(.increase)
        XCTAssertEqual(start.before, 0)
        XCTAssertEqual(start.receipt, .committed)
        XCTAssertEqual(start.after, 1)
        XCTAssertEqual(viewSession.state, start.after)

        let invalid = harness.send(.reject)
        XCTAssertEqual(invalid.receipt, .rejected(.invalid))
        XCTAssertEqual(invalid.before, invalid.after)

        production.close()
        let closed = harness.send(.increase)
        XCTAssertEqual(closed.receipt, .closed)
        XCTAssertEqual(closed.before, closed.after)
    }
}

private struct Counter: MachineDefinition {
    enum Intent: Sendable { case increase, reject }
    enum Rejection: Sendable, Equatable { case invalid }

    func transition(
        from state: Int,
        on input: MachineInput<Intent, Never>
    ) -> MachineDecision<Int, Never, Rejection, Never> {
        switch input {
        case .intent(.increase):
            .commit(state + 1)
        case .intent(.reject):
            .reject(.invalid)
        }
    }
}
