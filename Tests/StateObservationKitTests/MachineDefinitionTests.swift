import StateObservationKit
import XCTest

final class MachineDefinitionTests: XCTestCase {
    func testPureDefinitionUsesInitialAndUpdatedValueSeparately() {
        let definition = CounterDefinition()
        let initial = 0
        let decision = definition.transition(from: initial, on: .intent(.increment))

        guard case .commit(let next, effect: nil, output: nil) = decision else {
            return XCTFail("Expected a state-only commit")
        }
        XCTAssertEqual(initial, 0)
        XCTAssertEqual(next, 1)
    }

    func testStayCanCarryWorkAndRejectCarriesOnlyItsReason() {
        let definition = ExportDefinition()
        let noChange = definition.transition(from: 3, on: .intent(.export))
        let rejection = definition.transition(from: 0, on: .intent(.export))
        let completion = definition.transition(from: 3, on: .event(.finished))

        guard case .stay(effect: .render, output: nil) = noChange,
            case .reject(.empty) = rejection,
            case .stay(effect: nil, output: .didExport) = completion
        else {
            return XCTFail("Expected the typed export lifecycle")
        }
    }
}

private struct CounterDefinition: MachineDefinition {
    enum Intent: Sendable {
        case increment
    }

    func transition(
        from state: Int,
        on input: MachineInput<Intent, Never>
    ) -> MachineDecision<Int, Never, Never, Never> {
        switch input {
        case .intent(.increment):
            .commit(state + 1)
        }
    }
}

private struct ExportDefinition: MachineDefinition {
    enum Intent: Sendable { case export }
    enum Event: Sendable { case finished }
    enum Effect: Sendable { case render }
    enum Rejection: Sendable { case empty }
    enum Output: Sendable { case didExport }

    func transition(
        from state: Int,
        on input: MachineInput<Intent, Event>
    ) -> MachineDecision<Int, Effect, Rejection, Output> {
        switch input {
        case .intent(.export) where state > 0:
            .stay(effect: .render)
        case .intent(.export):
            .reject(.empty)
        case .event(.finished):
            .stay(output: .didExport)
        }
    }
}
