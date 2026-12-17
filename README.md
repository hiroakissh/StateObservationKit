# StateObservationKit

[日本語](README.ja.md) | [Roadmap](ROADMAP.md) | [ロードマップ](ROADMAP.ja.md) | [Architecture](docs/architecture.md) | [アーキテクチャ](docs/architecture.ja.md) | [Release Workflow](docs/release_workflow.md) | [リリース運用](docs/release_workflow.ja.md)

StateObservationKit is a Swift package for typed state transitions and effect admission in SwiftUI apps. This branch contains the Alpha candidate for 1.0. See the [0.4.0 README](https://github.com/hiroakissh/StateObservationKit/blob/0.4.0/README.md) for the published 0.4 API.

## Usage

A `MachineDefinition` defines state and inputs. Public inputs are intents, and service results arrive as internal events. The `Machine` owns state and lifecycle on the main actor. A view receives a `MachineSession` to observe state and send intents. A synchronous `send` returns an admission receipt. Effects can deliver internal events later.

```swift
import StateObservationKit

struct Counter: MachineDefinition {
    enum Intent: Sendable { case increment }

    func transition(
        from state: Int,
        on input: MachineInput<Intent, Never>
    ) -> MachineDecision<Int, Never, Never, Never> {
        switch input {
        case .intent(.increment):
            .commit(state + 1)
        }
    }
}

@MainActor
func updateCounter() -> Int? {
    let owner = Machine(definition: Counter(), initial: 0)
    let session = owner.session()
    session.send(.increment)
    return session.state
}

```

## Architecture Comparison (MVVM / TCA / StateObservationKit)

To quickly answer "Is this just MVVM with different names?" or "How is this different from TCA?", start with this summary.

| Architecture | Design Center | Characteristic |
| --- | --- | --- |
| MVVM | ViewModel | Easy to start, but responsibilities tend to accumulate |
| TCA | Reducer / Store | Highly consistent, but concepts and boilerplate grow faster |
| StateObservationKit | Machine / MachineDefinition | Makes transitions explicit and maps architecture into code with less ceremony |

See [Architecture Comparison](docs/architecture_comparison.md) for diagrams, trade-offs, and adoption guidance.

## Examples and validation

- Run the [timer, form, and shared session examples](Examples/TimerApp/README.md) with `swift run StateObservationKitTimerExample`.
- Import `StateObservationKit` in production. The `StateObservationKitTesting` product provides `TestMachine` for tests.
- See the [architecture](docs/architecture.md) and [1.0 contract](docs/v1/contract.ja.md).
- Run `./scripts/validate.sh` for package validation and `make build-examples` to build the example executable.

Requires Swift 6.2 or later, iOS 17 or later, or macOS 14 or later.

## License

See [LICENSE](LICENSE).
