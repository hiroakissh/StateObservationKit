import Foundation

/// Executes explicit `TransitionType` values for a `(state, action)` pair.
/// State is committed only through `dispatch(_:)`, after the matched transition's effect succeeds.
public actor TransitionDrivenStateMachine<T: TransitionType>: Sendable {
    public private(set) var state: T.State
    private var dispatching = false
    private var waiters: [(id: UUID, continuation: CheckedContinuation<Void, Error>)] = []
    var waitingCount: Int { waiters.count }
    private let stateHook: (@Sendable (T.State) -> Void)?
    private let transitionRecorder: TransitionRecorder<T>?

    public init(
        initial: T.State,
        hook: (@Sendable (T.State) -> Void)? = nil,
        transitionRecorder: TransitionRecorder<T>? = nil
    ) {
        self.state = initial
        self.stateHook = hook
        self.transitionRecorder = transitionRecorder
        transitionRecorder?.recordInitialState(initial)
        hook?(initial)
    }

    /// Resolves the current `(state, action)` pair, runs the transition effect, and commits the next state.
    /// - Throws: `TransitionDispatchError.invalidTransition` when no transition matches the current state and action,
    ///   `TransitionDispatchError.effectFailed` when the effect throws a non-cancellation error, or `CancellationError`.
    public func dispatch(_ action: T.Action) async throws {
        try await acquireTurn()
        defer { releaseTurn() }

        // Process follow-up actions iteratively so chained transitions do not grow the call stack.
        var pendingAction: T.Action? = action

        while let currentAction = pendingAction {
            try Task.checkCancellation()

            let previousState = state
            let transition = try matchTransition(for: currentAction)
            var followUpAction: T.Action?

            if let effect = transition.effect {
                do {
                    followUpAction = try await effect()
                } catch let error as CancellationError {
                    throw error
                } catch {
                    throw TransitionDispatchError<T>.effectFailed(
                        transition: transition,
                        message: String(describing: error)
                    )
                }
            }

            try Task.checkCancellation()
            state = transition.to
            transitionRecorder?.record(
                TransitionRecord(
                    action: currentAction,
                    transition: transition,
                    fromState: previousState,
                    toState: state,
                    followUpAction: followUpAction
                )
            )
            stateHook?(state)
            pendingAction = followUpAction
        }
    }

    // Actor isolation alone allows another dispatch to match stale state during await effect().
    private func acquireTurn() async throws {
        try Task.checkCancellation()
        guard dispatching else {
            dispatching = true
            return
        }

        let id = UUID()
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                waiters.append((id, continuation))
            }
        } onCancel: {
            Task { await self.cancelWaiter(id) }
        }
    }

    private func cancelWaiter(_ id: UUID) {
        guard let index = waiters.firstIndex(where: { $0.id == id }) else { return }
        waiters.remove(at: index).continuation.resume(throwing: CancellationError())
    }

    private func releaseTurn() {
        if waiters.isEmpty {
            dispatching = false
        } else {
            // Transfer ownership directly. Even a cancelled recipient must release its turn.
            waiters.removeFirst().continuation.resume()
        }
    }

    private func matchTransition(for action: T.Action) throws -> T {
        guard let transition = T.allCases.first(where: { $0.from == state && $0.action == action }) else {
            throw TransitionDispatchError<T>.invalidTransition(state: state, action: action)
        }

        return transition
    }
}
