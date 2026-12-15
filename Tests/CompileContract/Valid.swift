import StateObservationKit

struct Counter: MachineDefinition {
    enum Intent: Sendable { case increment }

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
