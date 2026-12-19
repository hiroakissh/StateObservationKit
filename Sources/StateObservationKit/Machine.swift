import Foundation
#if canImport(Observation)
import Observation
#endif

/// The outcome of synchronous admission. A committed or stayed receipt does
/// not describe work performed by an asynchronous effect.
public enum MachineReceipt<Rejection: Sendable>: Sendable {
    case committed
    case stayed
    case rejected(Rejection)
    case closed
    case reentrant
    case effectUnavailable
    case effectCapacityExceeded
    case outputUnavailable
}

extension MachineReceipt: Equatable where Rejection: Equatable {}

@MainActor
private final class MachineTraceState {
    private let machine = UUID()
    private let options: MachineTraceOptions
    private var sequence: UInt64 = 0
    private(set) var failures = 0

    init(_ options: MachineTraceOptions) { self.options = options }

    func nextSequence() -> UInt64 {
        sequence &+= 1
        return sequence
    }

    func emit(sequence: UInt64, cause: UInt64?, outcome: MachineTraceRecord.Outcome) {
        do {
            try options.sink(.init(machine: machine, label: options.label, sequence: sequence, cause: cause, outcome: outcome))
        } catch {
            failures += 1
        }
    }
}

/// Owns one feature's state and its lifecycle on the MainActor.
#if canImport(Observation)
@Observable
#endif
@MainActor
public final class Machine<Definition: MachineDefinition> {
    public private(set) var state: Definition.State
    public private(set) var isClosed = false
    private let definition: Definition
    private let trace: MachineTraceState?
    private let effects: MachineEffectQueue<Definition>?
    private let output: (@MainActor (Definition.Output) -> Void)?
    #if canImport(Observation)
    @ObservationIgnored private var isProcessing = false
    private var effectCapacityRevision: UInt64 = 0
    #else
    private var isProcessing = false
    #endif

    public init(
        definition: Definition,
        initial: Definition.State,
        effects: MachineEffectConfiguration<Definition>? = nil,
        trace: MachineTraceOptions? = nil,
        output: (@MainActor (Definition.Output) -> Void)? = nil
    ) {
        self.definition = definition
        self.state = initial
        self.trace = trace.map(MachineTraceState.init)
        self.effects = effects.map(MachineEffectQueue.init(configuration:))
        self.output = output
        #if canImport(Observation)
        self.effects?.capacityChanged = { [weak self] in self?.publishEffectCapacityChange() }
        #endif
    }

    /// Number of enabled trace sink calls that threw. This count does not
    /// include events evicted by a recorder's retention budget.
    public var traceSinkFailureCount: Int { trace?.failures ?? 0 }

    /// Exposes read and intent permissions without transferring lifecycle ownership.
    public func session() -> MachineSession<Definition> {
        MachineSession(owner: self)
    }

    /// A snapshot of admission. It evaluates the pure definition without
    /// publishing state or reserving work. With Observation, effectful
    /// admission also tracks changes to the machine’s effect capacity.
    public func canSend(_ intent: Definition.Intent) -> Bool {
        guard !isClosed, !isProcessing else { return false }
        isProcessing = true
        defer { isProcessing = false }

        switch definition.transition(from: state, on: .intent(intent)) {
        case .commit(_, let effect, let output), .stay(let effect, let output):
            return preflight(effect: effect, output: output, observeCapacity: true).rejection == nil
        case .reject:
            return false
        }
    }

    @discardableResult
    public func send(_ intent: Definition.Intent) -> MachineReceipt<Definition.Rejection> {
        admit(.intent(intent), cause: nil)
    }

    private func admit(
        _ input: MachineInput<Definition.Intent, Definition.Event>,
        cause: UInt64?
    ) -> MachineReceipt<Definition.Rejection> {
        guard !isClosed else { return .closed }
        guard !isProcessing else { return .reentrant }
        isProcessing = true
        defer { isProcessing = false }
        let sequence = trace?.nextSequence()
        let receipt = apply(input, sequence: sequence)
        if let sequence { trace?.emit(sequence: sequence, cause: cause, outcome: receipt.traceOutcome) }
        return receipt
    }

    private func apply(
        _ input: MachineInput<Definition.Intent, Definition.Event>,
        sequence: UInt64?
    ) -> MachineReceipt<Definition.Rejection> {
        switch definition.transition(from: state, on: input) {
        case .commit(let next, let effect, let output):
            let admission = preflight(effect: effect, output: output)
            if let rejection = admission.rejection { return rejection }
            // No other admission can claim the accepted slot before publication.
            // Start work only after the state write has completed.
            state = next
            schedule(effect, policy: admission.policy, cause: sequence)
            if let output { self.output?(output) }
            return .committed
        case .stay(let effect, let output):
            let admission = preflight(effect: effect, output: output)
            if let rejection = admission.rejection { return rejection }
            schedule(effect, policy: admission.policy, cause: sequence)
            if let output { self.output?(output) }
            return .stayed
        case .reject(let rejection):
            return .rejected(rejection)
        }
    }

    /// Closes admission. Returns false during synchronous delivery; the owner
    /// can close the machine once delivery returns.
    @discardableResult
    public func close() -> Bool {
        guard !isProcessing else { return false }
        if isClosed { return true }
        isProcessing = true
        defer { isProcessing = false }
        isClosed = true
        effects?.close()
        if let sequence = trace?.nextSequence() { trace?.emit(sequence: sequence, cause: nil, outcome: .closed) }
        return true
    }

    package var effectsAreIdle: Bool { effects?.isIdle ?? true }

    package func waitForEffects() async -> Bool {
        await effects?.waitForIdle() ?? !Task.isCancelled
    }

    private func preflight(
        effect: Definition.Effect?,
        output: Definition.Output?,
        observeCapacity: Bool = false
    ) -> (policy: MachineEffectPolicy<Definition.EffectKey>?, rejection: MachineReceipt<Definition.Rejection>?) {
        if output != nil && self.output == nil { return (nil, .outputUnavailable) }
        guard let effect else { return (nil, nil) }
        guard let effects else { return (nil, .effectUnavailable) }
        #if canImport(Observation)
        if observeCapacity { _ = effectCapacityRevision }
        #endif
        let policy = effects.policy(for: effect)
        guard effects.canAccept(policy) else { return (nil, .effectCapacityExceeded) }
        return (policy, nil)
    }

    private func schedule(
        _ effect: Definition.Effect?,
        policy: MachineEffectPolicy<Definition.EffectKey>?,
        cause: UInt64?
    ) {
        guard let effect, let policy else { return }
        effects?.enqueue(effect, policy: policy) { [weak self] event in
            _ = self?.admit(.event(event), cause: cause)
        }
    }

    private func publishEffectCapacityChange() {
        #if canImport(Observation)
        // Observation callbacks run synchronously. Keep admission and close
        // guarded just as they are during state and lifecycle publication.
        let wasProcessing = isProcessing
        isProcessing = true
        defer { isProcessing = wasProcessing }
        effectCapacityRevision &+= 1
        #endif
    }

}

private extension MachineReceipt {
    var traceOutcome: MachineTraceRecord.Outcome {
        switch self {
        case .committed: .committed
        case .stayed: .stayed
        case .rejected, .reentrant: .rejected
        case .effectUnavailable, .outputUnavailable: .unavailable
        case .effectCapacityExceeded: .capacityExceeded
        case .closed: .closed
        }
    }
}

/// A non-owning handle suitable for an application consumer or a View.
/// Owners must explicitly close before releasing the machine if a consumer
/// may remain alive. Weak-reference zeroing is not an Observation event.
@MainActor
public struct MachineSession<Definition: MachineDefinition> {
    private weak var owner: Machine<Definition>?

    fileprivate init(owner: Machine<Definition>) {
        self.owner = owner
    }

    public var state: Definition.State? { owner?.state }
    public var isClosed: Bool { owner?.isClosed ?? true }

    public func canSend(_ intent: Definition.Intent) -> Bool {
        owner?.canSend(intent) ?? false
    }

    @discardableResult
    public func send(_ intent: Definition.Intent) -> MachineReceipt<Definition.Rejection> {
        owner?.send(intent) ?? .closed
    }
}
