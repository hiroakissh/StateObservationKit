#if canImport(SwiftUI) && canImport(Observation)
import StateObservationKit
import SwiftUI

private struct SessionDefinition: MachineDefinition {
    struct State: Equatable, Sendable {
        var title: String
    }

    enum Intent: Sendable {
        case rename(String)
    }

    func transition(
        from state: State,
        on input: MachineInput<Intent, Never>
    ) -> MachineDecision<State, Never, Never, Never> {
        switch input {
        case .intent(.rename(let title)):
            title == state.title ? .stay() : .commit(.init(title: title))
        }
    }
}

@MainActor
final class SessionOwners {
    fileprivate let a = Machine(definition: SessionDefinition(), initial: .init(title: "A"))
    fileprivate let b = Machine(definition: SessionDefinition(), initial: .init(title: "B"))
}

@MainActor
struct SessionWorkspace: View {
    let owners: SessionOwners

    var body: some View {
        NavigationStack {
            List {
                Section("Session A") {
                    LabeledContent("Current title", value: owners.a.state.title)
                    NavigationLink("Edit A") {
                        SessionScreen(session: owners.a.session())
                    }
                    NavigationLink("Inspect A") {
                        SessionScreen(session: owners.a.session())
                    }
                    Button("Close A") { owners.a.close() }
                        .disabled(owners.a.isClosed)
                }
                Section("Session B") {
                    LabeledContent("Current title", value: owners.b.state.title)
                    NavigationLink("Edit B") {
                        SessionScreen(session: owners.b.session())
                    }
                    Button("Close B") { owners.b.close() }
                        .disabled(owners.b.isClosed)
                }
            }
            .navigationTitle("Feature sessions")
        }
    }
}

@MainActor
private struct SessionScreen: View {
    let session: MachineSession<SessionDefinition>

    var body: some View {
        Form {
            if session.isClosed {
                Text("Session closed")
            } else {
                TextField("Title", text: session.binding(\.title, fallback: "", send: SessionDefinition.Intent.rename))
                    .disabled(!session.canSend(.rename(session.state?.title ?? "")))
            }
        }
        .navigationTitle(session.state?.title ?? "")
    }
}
#endif
