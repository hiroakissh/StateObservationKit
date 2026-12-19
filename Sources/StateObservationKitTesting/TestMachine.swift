import StateObservationKit

/// Drives the production Machine and captures the synchronous admission boundary.
@MainActor
public struct TestMachine<Definition: MachineDefinition> {
    public enum EffectDrain: Equatable, Sendable {
        case idle
        case timedOut
        case cancelled
    }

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
        _ = await machine.waitForEffects()
    }

    /// Bounds the test driver's wait for running and queued effects. A timeout
    /// leaves the machine and its services running. Cancellation stops waiting.
    public func waitForEffects(until deadline: ContinuousClock.Instant) async -> EffectDrain {
        if Task.isCancelled { return .cancelled }
        if machine.effectsAreIdle { return .idle }
        if deadline <= ContinuousClock.now { return .timedOut }

        let result = await withTaskGroup(of: EffectDrain.self) { group in
            group.addTask { await machine.waitForEffects() ? .idle : .cancelled }
            group.addTask {
                do {
                    try await ContinuousClock().sleep(until: deadline)
                    return .timedOut
                } catch {
                    return .cancelled
                }
            }
            let first = await group.next() ?? .cancelled
            group.cancelAll()
            return first
        }
        return Task.isCancelled ? .cancelled : result
    }

    public func send(_ intent: Definition.Intent) -> Step {
        let before = machine.state
        let receipt = machine.send(intent)
        return Step(before: before, receipt: receipt, after: machine.state)
    }
}
