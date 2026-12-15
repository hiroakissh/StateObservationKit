import Foundation

/// A small domain value used by the form-submission integration example.
public struct FormSubmissionDraft: Equatable, Sendable {
    public var title: String
    public var body: String

    public init(title: String = "", body: String = "") {
        self.title = title
        self.body = body
    }

    public var isValid: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

public enum FormSubmissionState: StateType {
    case idle
    case editing(FormSubmissionDraft)
    case submitting(FormSubmissionDraft)
    case submitted(FormSubmissionDraft)
    case failed(FormSubmissionDraft, message: String)
}

public enum FormSubmissionAction: ActionType {
    case start
    case titleChanged(String)
    case bodyChanged(String)
    case submit
    case succeeded
    case failed(String)
    case retry
    case reset
}

/// The application-facing boundary for the form submission example.
/// Implementations belong to the Infrastructure or outer application layer.
public protocol FormSubmissionUseCaseProtocol: Sendable {
    func submit(_ draft: FormSubmissionDraft) async throws
}

/// Dependencies are assembled at the application edge and passed inward.
public struct FormSubmissionEnvironment: Sendable {
    public let useCase: any FormSubmissionUseCaseProtocol

    public init(useCase: any FormSubmissionUseCaseProtocol) {
        self.useCase = useCase
    }

    public static let preview = Self(useCase: InMemoryFormSubmissionUseCase())
}

/// A deliberately small concrete use case for previews and sample applications.
/// Replace it with a repository-backed implementation in production.
public actor InMemoryFormSubmissionUseCase: FormSubmissionUseCaseProtocol {
    public private(set) var submittedDrafts: [FormSubmissionDraft] = []

    public init() {}

    public func submit(_ draft: FormSubmissionDraft) async throws {
        submittedDrafts.append(draft)
    }
}

public enum FormSubmissionExample {
    public static func canSend(
        state: FormSubmissionState,
        action: FormSubmissionAction
    ) -> Bool {
        switch (state, action) {
        case (.idle, .start):
            return true
        case (.editing, .titleChanged), (.editing, .bodyChanged):
            return true
        case let (.editing(draft), .submit):
            return draft.isValid
        case (.submitting, .succeeded), (.submitting, .failed):
            return true
        case (.submitted, .reset), (.failed, .retry), (.failed, .reset):
            return true
        case (.idle, _), (.editing, _), (.submitting, _), (.submitted, _):
            return false
        case (.failed, _):
            return false
        }
    }

    public static func reduce(
        state: inout FormSubmissionState,
        action: FormSubmissionAction
    ) {
        switch state {
        case .idle:
            switch action {
            case .start:
                state = .editing(FormSubmissionDraft())
            case .titleChanged, .bodyChanged, .submit, .succeeded, .failed, .retry, .reset:
                break
            }

        case .editing(let draft):
            switch action {
            case .titleChanged(let title):
                state = .editing(FormSubmissionDraft(title: title, body: draft.body))
            case .bodyChanged(let body):
                state = .editing(FormSubmissionDraft(title: draft.title, body: body))
            case .submit:
                state = .submitting(draft)
            case .start, .succeeded, .failed, .retry, .reset:
                break
            }

        case .submitting(let draft):
            switch action {
            case .succeeded:
                state = .submitted(draft)
            case .failed(let message):
                state = .failed(draft, message: message)
            case .start, .titleChanged, .bodyChanged, .submit, .retry, .reset:
                break
            }

        case .submitted:
            switch action {
            case .reset:
                state = .idle
            case .start, .titleChanged, .bodyChanged, .submit, .succeeded, .failed, .retry:
                break
            }

        case .failed(let draft, _):
            switch action {
            case .retry:
                state = .submitting(draft)
            case .reset:
                state = .idle
            case .start, .titleChanged, .bodyChanged, .submit, .succeeded, .failed:
                break
            }
        }
    }
}

#if canImport(Observation)
import Observation

@Observable
@MainActor
/// Application-layer example showing a protocol-injected use case around a machine.
public final class FormSubmissionScreenModel {
    @ObservationIgnored
    private let stateProvider: @MainActor () -> FormSubmissionState
    @ObservationIgnored
    private let canSendAction: @MainActor (FormSubmissionAction) -> Bool
    @ObservationIgnored
    private let sendAction: @MainActor (FormSubmissionAction) async -> FormSubmissionState
    @ObservationIgnored
    private let useCase: any FormSubmissionUseCaseProtocol
    @ObservationIgnored
    private var pendingTransition: Task<TransitionResult, Never>?

    private struct TransitionResult {
        var state: FormSubmissionState
        var submissionDraft: FormSubmissionDraft? = nil
    }

    public init<Machine: ObservationStateMachineType>(
        machine: Machine,
        environment: FormSubmissionEnvironment
    ) where Machine.State == FormSubmissionState, Machine.Action == FormSubmissionAction {
        self.stateProvider = { machine.state }
        self.canSendAction = { machine.canSend($0) }
        self.sendAction = { await machine.send($0) }
        self.useCase = environment.useCase
    }

    public convenience init(environment: FormSubmissionEnvironment = .preview) {
        let machine = ObservationDrivenStateMachine<FormSubmissionState, FormSubmissionAction>(
            initial: .idle,
            canSend: { state, action in
                FormSubmissionExample.canSend(state: state, action: action)
            },
            reducer: { state, action in
                FormSubmissionExample.reduce(state: &state, action: action)
            }
        )
        self.init(machine: machine, environment: environment)
    }

    public var state: FormSubmissionState {
        stateProvider()
    }

    public func canSend(_ action: FormSubmissionAction) -> Bool {
        canSendAction(action)
    }

    /// Fire-and-forget UI entry point. Inputs are queued in call order.
    public func send(_ action: FormSubmissionAction) {
        _ = enqueueInput(action)
    }

    /// Waits for this input and, for an accepted submission, its follow-up action.
    @discardableResult
    public func sendAndWait(_ action: FormSubmissionAction) async -> FormSubmissionState {
        guard let input = enqueueInput(action) else { return state }
        return await input.value
    }

    private func enqueueInput(_ action: FormSubmissionAction) -> Task<FormSubmissionState, Never>? {
        switch action {
        case .succeeded, .failed:
            return nil
        case .start, .titleChanged, .bodyChanged, .reset, .submit, .retry:
            let transition = enqueueTransition(action)
            return Task { [weak self, useCase] in
                let result = await transition.value
                guard let draft = result.submissionDraft else { return result.state }

                let followUp: FormSubmissionAction
                do {
                    try await useCase.submit(draft)
                    followUp = .succeeded
                } catch {
                    followUp = .failed(error.localizedDescription)
                }

                guard let self else { return result.state }
                return await self.enqueueTransition(followUp).value.state
            }
        }
    }

    private func enqueueTransition(_ action: FormSubmissionAction) -> Task<TransitionResult, Never> {
        let previousTransition = pendingTransition
        let transition = Task { [stateProvider, canSendAction, sendAction] in
            _ = await previousTransition?.value
            switch action {
            case .submit, .retry:
                guard canSendAction(action) else { return TransitionResult(state: stateProvider()) }
                let state = await sendAction(action)
                if case .submitting(let draft) = state {
                    return TransitionResult(state: state, submissionDraft: draft)
                }
                return TransitionResult(state: state)
            case .start, .titleChanged, .bodyChanged, .reset, .succeeded, .failed:
                return TransitionResult(state: await sendAction(action))
            }
        }
        pendingTransition = transition
        return transition
    }
}
#endif
