import StateObservationKit

/// Drives the production Machine and captures the synchronous admission boundary.
@MainActor
public struct TestMachine<Definition: MachineDefinition> {
    public struct Step: Sendable {
        public let before: Definition.State
        public let receipt: MachineReceipt<Definition.Rejection>
        public let after: Definition.State
    }

    public let machine: Machine<Definition>

    public init(machine: Machine<Definition>) {
        self.machine = machine
    }

    public init(
        definition: Definition,
        initial: Definition.State,
        output: (@MainActor (Definition.Output) -> Void)? = nil
    ) {
        self.machine = Machine(definition: definition, initial: initial, output: output)
    }

    /// Waits for work and follow-up effects to drain. Controlled services must
    /// release or cancel their work as part of the test scenario. Call this
    /// only from the external test driver, never from an effect handler.
    public func waitForEffects() async {
        await machine.waitForEffects()
    }

    public func send(_ intent: Definition.Intent) -> Step {
        let before = machine.state
        let receipt = machine.send(intent)
        return Step(before: before, receipt: receipt, after: machine.state)
    }
}
