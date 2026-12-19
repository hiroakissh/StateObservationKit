/// A value-based specification evaluated synchronously by the runtime.
/// Implementations must be pure. Put I/O in effect handlers.
public protocol MachineDefinition: Sendable {
    associatedtype State: Equatable & Sendable
    associatedtype Intent: Sendable
    associatedtype Event: Sendable = Never
    associatedtype Effect: Sendable = Never
    associatedtype EffectKey: Hashable & Sendable = Never
    associatedtype Rejection: Sendable = Never
    associatedtype Output: Sendable = Never

    func transition(
        from state: State,
        on input: MachineInput<Intent, Event>
    ) -> MachineDecision<State, Effect, Rejection, Output>
}

/// Inputs that a definition may handle. A runtime's public send entry point
/// accepts the definition's Intent type. Events enter through the effect boundary.
public enum MachineInput<Intent: Sendable, Event: Sendable>: Sendable {
    case intent(Intent)
    case event(Event)
}

/// The outcome proposed by a pure transition, before runtime admission.
public enum MachineDecision<State: Sendable, Effect: Sendable, Rejection: Sendable, Output: Sendable>: Sendable {
    /// Replace state and optionally reserve one effect and one output.
    case commit(State, effect: Effect? = nil, output: Output? = nil)
    /// Keep the state and optionally reserve one effect and one output.
    case stay(effect: Effect? = nil, output: Output? = nil)
    /// Keep the state and reserve no effects or outputs.
    case reject(Rejection)
}
