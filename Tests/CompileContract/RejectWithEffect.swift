import StateObservationKit

enum Effect: Sendable { case write }
enum Rejection: Sendable { case invalid }

let decision: MachineDecision<Int, Effect, Rejection, Never> = .reject(.invalid, effect: Effect.write)
