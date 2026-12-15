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
struct SessionWorkspace: View {
    @State private var ownerA = Machine(definition: SessionDefinition(), initial: .init(title: "A"))
    @State private var ownerB = Machine(definition: SessionDefinition(), initial: .init(title: "B"))

    var body: some View {
        NavigationStack {
            List {
                Section("Session A") {
                    NavigationLink("Edit A") {
                        SessionScreen(session: ownerA.session())
                    }
                    NavigationLink("Inspect A") {
                        SessionScreen(session: ownerA.session())
                    }
                    Button("Close A") { ownerA.close() }
                        .disabled(ownerA.isClosed)
                }
                Section("Session B") {
                    NavigationLink("Edit B") {
                        SessionScreen(session: ownerB.session())
                    }
                    Button("Close B") { ownerB.close() }
                        .disabled(ownerB.isClosed)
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
