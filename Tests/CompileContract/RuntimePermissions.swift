import StateObservationKit

enum ExportIntent: Sendable { case start }
enum ExportEvent: Sendable { case finished }

struct Export: MachineDefinition {
    func transition(
        from state: Int,
        on input: MachineInput<ExportIntent, ExportEvent>
    ) -> MachineDecision<Int, Never, Never, Never> {
        .stay()
    }
}

@MainActor
func wrongInput(_ session: MachineSession<Export>) {
    session.send(ExportEvent.finished)
}

@MainActor
func wrongPermission(_ session: MachineSession<Export>) {
    session.close()
}
