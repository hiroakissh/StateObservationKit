#if canImport(SwiftUI) && canImport(Observation)
import Foundation
import StateObservationKit
import SwiftUI

struct Draft: Equatable, Sendable {
    var title = ""
    var body = ""

    var isValid: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

protocol SubmissionService: Sendable {
    func submit(_ draft: Draft) async throws
}

actor InMemorySubmissionService: SubmissionService {
    private(set) var submitted: [Draft] = []

    func submit(_ draft: Draft) {
        submitted.append(draft)
    }
}

private struct SubmissionDefinition: MachineDefinition {
    struct State: Equatable {
        enum Phase: Equatable {
            case editing
            case submitting
            case submitted
            case failed
        }

        var draft = Draft()
        var phase: Phase = .editing
    }

    enum Intent {
        case changeTitle(String)
        case changeBody(String)
        case submit
        case reset
    }

    enum Event {
        case submitted
        case submissionFailed
    }

    enum Rejection {
        case unavailable
        case incomplete
    }

    func transition(
        from state: State,
        on input: MachineInput<Intent, Event>
    ) -> MachineDecision<State, Draft, Rejection, Never> {
        var next = state
        switch input {
        case .intent(.changeTitle(let title)):
            guard state.phase == .editing else { return .reject(.unavailable) }
            next.draft.title = title
        case .intent(.changeBody(let body)):
            guard state.phase == .editing else { return .reject(.unavailable) }
            next.draft.body = body
        case .intent(.submit):
            guard state.phase == .editing || state.phase == .failed else { return .reject(.unavailable) }
            guard state.draft.isValid else { return .reject(.incomplete) }
            next.phase = .submitting
            return .commit(next, effect: state.draft)
        case .intent(.reset):
            guard state.phase != .submitting else { return .reject(.unavailable) }
            return .commit(.init())
        case .event(.submitted):
            guard state.phase == .submitting else { return .reject(.unavailable) }
            next.phase = .submitted
        case .event(.submissionFailed):
            guard state.phase == .submitting else { return .reject(.unavailable) }
            next.phase = .failed
        }
        return .commit(next)
    }
}

@MainActor
struct FormSubmissionView: View {
    @State private var owner: Machine<SubmissionDefinition>

    init(service: any SubmissionService) {
        _owner = State(initialValue: Self.makeOwner(service: service))
    }

    var body: some View {
        SubmissionForm(session: owner.session())
    }

    private static func makeOwner(service: any SubmissionService) -> Machine<SubmissionDefinition> {
        Machine(
            definition: SubmissionDefinition(),
            initial: .init(),
            effects: .init(limits: .init(running: 1, waiting: 0)) { draft in
                do {
                    try await service.submit(draft)
                    return .submitted
                } catch {
                    return .submissionFailed
                }
            }
        )
    }
}

@MainActor
private struct SubmissionForm: View {
    let session: MachineSession<SubmissionDefinition>

    var body: some View {
        Form {
            switch session.state?.phase {
            case .editing:
                TextField("Title", text: session.binding(\.draft.title, fallback: "", send: SubmissionDefinition.Intent.changeTitle))
                TextField("Body", text: session.binding(\.draft.body, fallback: "", send: SubmissionDefinition.Intent.changeBody))
                submit("Submit")
            case .submitting:
                ProgressView("Submitting")
            case .submitted:
                Text("Submitted")
                Button("New draft") { session.send(.reset) }
            case .failed:
                Text("Submission failed")
                submit("Retry")
                Button("Discard draft") { session.send(.reset) }
            case nil:
                Text("Form closed")
            }
        }
    }

    private func submit(_ title: String) -> some View {
        Button(title) { session.send(.submit) }
            .disabled(!session.canSend(.submit))
    }
}
#endif
