#if canImport(SwiftUI) && canImport(Observation)
import SwiftUI

/// A development-only view of reducer phase and queue depth.
@MainActor
public struct ObservationDebugOverlay<State: Equatable & Sendable, Action: Sendable>: View {
    private let machine: ObservationDrivenStateMachine<State, Action>
    private let title: String

    public init(
        machine: ObservationDrivenStateMachine<State, Action>,
        title: String = "StateObservationKit Debug"
    ) {
        self.machine = machine
        self.title = title
    }

    public var body: some View {
        let snapshot = machine.debugSnapshot

        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.bold())
            Text("Phase: \(snapshot.lastPhase?.rawValue ?? "—")")
            Text("Pending: \(snapshot.pendingActionCount)")
        }
        .font(.caption2)
        .padding(8)
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
    }
}
#endif
