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
    case outputUnavailable
}

extension MachineReceipt: Equatable where Rejection: Equatable {}

/// Owns one feature's state and its lifecycle on the MainActor.
#if canImport(Observation)
@Observable
#endif
@MainActor
public final class Machine<Definition: MachineDefinition> {
    public private(set) var state: Definition.State
    public private(set) var isClosed = false
    private let definition: Definition
    private let output: (@MainActor (Definition.Output) -> Void)?
    #if canImport(Observation)
    @ObservationIgnored private var isProcessing = false
    #else
    private var isProcessing = false
    #endif

    public init(
        definition: Definition,
        initial: Definition.State,
        output: (@MainActor (Definition.Output) -> Void)? = nil
    ) {
        self.definition = definition
        self.state = initial
        self.output = output
    }

    /// Exposes read and intent permissions without transferring lifecycle ownership.
    public func session() -> MachineSession<Definition> {
        MachineSession(owner: self)
    }

    /// A snapshot of admission. It evaluates the pure definition without
    /// publishing state or reserving work.
    public func canSend(_ intent: Definition.Intent) -> Bool {
        guard !isClosed, !isProcessing else { return false }
        isProcessing = true
        defer { isProcessing = false }

        switch definition.transition(from: state, on: .intent(intent)) {
        case .commit(_, let effect, let output), .stay(let effect, let output):
            return unavailable(effect: effect, output: output) == nil
        case .reject:
            return false
        }
    }

    @discardableResult
    public func send(_ intent: Definition.Intent) -> MachineReceipt<Definition.Rejection> {
        guard !isClosed else { return .closed }
        guard !isProcessing else { return .reentrant }
        isProcessing = true
        defer { isProcessing = false }

        switch definition.transition(from: state, on: .intent(intent)) {
        case .commit(let next, let effect, let output):
            if let rejection = unavailable(effect: effect, output: output) { return rejection }
            state = next
            if let output { self.output?(output) }
            return .committed
        case .stay(let effect, let output):
            if let rejection = unavailable(effect: effect, output: output) { return rejection }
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
        return true
    }

    private func unavailable(
        effect: Definition.Effect?,
        output: Definition.Output?
    ) -> MachineReceipt<Definition.Rejection>? {
        if effect != nil { return .effectUnavailable }
        if output != nil && self.output == nil { return .outputUnavailable }
        return nil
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
