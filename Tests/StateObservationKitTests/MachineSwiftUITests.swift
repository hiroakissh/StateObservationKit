#if canImport(SwiftUI) && canImport(Observation)
import StateObservationKit
import SwiftUI
import XCTest

final class MachineSwiftUITests: XCTestCase {
    @MainActor
    func testBindingAndTwoConsumersShareOneOwner() async {
        let ownerA = Machine(definition: Editor(), initial: .init(title: "A"))
        let ownerB = Machine(definition: Editor(), initial: .init(title: "B"))
        var departed: MachineSession<Editor>? = ownerA.session()
        let observing = ownerA.session()
        guard let binding = departed?.binding(\.title, fallback: "", send: Editor.Intent.edit) else {
            return XCTFail("Screen A should have a session")
        }
        binding.wrappedValue = "Updated A"
        XCTAssertEqual(observing.state?.title, "Updated A")
        XCTAssertEqual(ownerB.state.title, "B")

        departed = nil
        XCTAssertFalse(observing.isClosed)
        XCTAssertEqual(observing.send(.edit("Second edit")), .committed)
        XCTAssertEqual(binding.wrappedValue, "Second edit")
        ownerA.close()
        binding.wrappedValue = "Ignored"
        XCTAssertEqual(ownerA.state.title, "Second edit")
        XCTAssertEqual(ownerB.state.title, "B")
    }
}

private struct Editor: MachineDefinition {
    struct State: Equatable, Sendable { var title: String }
    enum Intent: Sendable { case edit(String) }

    func transition(
        from state: State,
        on input: MachineInput<Intent, Never>
    ) -> MachineDecision<State, Never, Never, Never> {
        switch input {
        case .intent(.edit(let title)):
            .commit(.init(title: title))
        }
    }
}
#endif
