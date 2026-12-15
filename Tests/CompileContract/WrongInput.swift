import StateObservationKit

enum Intent: Sendable { case start }
enum Event: Sendable { case finished }

let input: MachineInput<Intent, Event> = .intent(Event.finished)
