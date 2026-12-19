#if canImport(SwiftUI) && canImport(Observation)
import SwiftUI

@MainActor
public extension MachineSession {
    /// Reads the most recent state and forwards edits as typed intents.
    /// Use a fallback for when the view outlives its owning machine.
    func binding<Value>(
        _ keyPath: KeyPath<Definition.State, Value>,
        fallback: Value,
        send intent: @escaping (Value) -> Definition.Intent
    ) -> Binding<Value> {
        Binding(
            get: { self.state?[keyPath: keyPath] ?? fallback },
            set: { self.send(intent($0)) }
        )
    }
}
#endif
