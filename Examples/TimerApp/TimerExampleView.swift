#if canImport(SwiftUI) && canImport(Observation)
import StateObservationKit
import SwiftUI

private struct TimerDefinition: MachineDefinition {
    enum State: Equatable {
        case idle
        case running(Int)
        case paused(Int)
        case completed
    }

    enum Intent {
        case start(Int)
        case pause
        case resume
        case reset
    }

    enum Event {
        case elapsed
    }

    enum Effect {
        case tick
        case cancel
    }

    enum EffectKey {
        case clock
    }

    enum Rejection {
        case unavailable
    }

    func transition(
        from state: State,
        on input: MachineInput<Intent, Event>
    ) -> MachineDecision<State, Effect, Rejection, Never> {
        switch input {
        case .intent(.start(let seconds)):
            guard case .idle = state else { return .reject(.unavailable) }
            return .commit(.running(max(1, seconds)), effect: .tick)
        case .intent(.pause):
            guard case .running(let seconds) = state else { return .reject(.unavailable) }
            return .commit(.paused(seconds), effect: .cancel)
        case .intent(.resume):
            guard case .paused(let seconds) = state else { return .reject(.unavailable) }
            return .commit(.running(seconds), effect: .tick)
        case .intent(.reset):
            switch state {
            case .idle: return .reject(.unavailable)
            case .paused, .completed: return .commit(.idle)
            case .running: return .commit(.idle, effect: .cancel)
            }
        case .event(.elapsed):
            guard case .running(let seconds) = state else { return .reject(.unavailable) }
            return seconds > 1 ? .commit(.running(seconds - 1), effect: .tick) : .commit(.completed)
        }
    }
}

@MainActor
struct TimerExampleView: View {
    let duration: Int
    @State private var owner = Machine(
        definition: TimerDefinition(),
        initial: .idle,
        effects: .init(limits: .init(running: 1, waiting: 1), policy: { _ in .latest(.clock) }) { effect in
            switch effect {
            case .tick:
                do {
                    try await Task.sleep(for: .seconds(1))
                    return .elapsed
                } catch {
                    return nil
                }
            case .cancel:
                return nil
            }
        }
    )

    var body: some View {
        TimerControls(session: owner.session(), duration: duration)
    }
}

@MainActor
private struct TimerControls: View {
    let session: MachineSession<TimerDefinition>
    let duration: Int

    var body: some View {
        VStack(spacing: 16) {
            switch session.state {
            case .idle:
                Text("Timer ready")
                control("Start", intent: .start(duration))
            case .running(let seconds):
                Text("Running: \(seconds)s")
                control("Pause", intent: .pause)
                control("Reset", intent: .reset)
            case .paused(let seconds):
                Text("Paused: \(seconds)s")
                control("Resume", intent: .resume)
                control("Reset", intent: .reset)
            case .completed:
                Text("Completed")
                control("Reset", intent: .reset)
            case nil:
                Text("Timer closed")
            }
        }
        .padding()
    }

    private func control(_ title: String, intent: TimerDefinition.Intent) -> some View {
        Button(title) { session.send(intent) }
            .disabled(!session.canSend(intent))
    }
}
#endif
