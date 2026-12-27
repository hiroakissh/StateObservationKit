# StateObservationKit

> **PREPUBLICATION DRAFT / HOLD.** 1.0.0 is not published. Current stable: 0.4.1. The macOS quantitative drawing gate remains unresolved.

[日本語](README.ja.md) | [Roadmap](ROADMAP.md) | [ロードマップ](ROADMAP.ja.md) | [Architecture](docs/architecture.md) | [アーキテクチャ](docs/architecture.ja.md) | [Release Workflow](docs/release_workflow.md) | [リリース運用](docs/release_workflow.ja.md)

StateObservationKit is a Swift package for typed state transitions and effect admission in SwiftUI apps. On publication, version 1.0.0 will establish the source and documented behavior compatibility contract for the Runtime and Testing libraries. See the [1.0.0 release notes](docs/releases/1.0.0.md) and [compatibility contract](docs/v1/contract.ja.md) for supported scope and measurement limitations.

## Install with SwiftPM

For the currently published stable 0.4.1 API, see the [0.4.1 README](https://github.com/hiroakissh/StateObservationKit/blob/0.4.1/README.md). The [1.0.0-rc.1 release](https://github.com/hiroakissh/StateObservationKit/releases/tag/1.0.0-rc.1) is the preceding prerelease.

Use the exact version in the manifest below **only after** the `1.0.0` tag and GitHub Release have been published. Before publication, replace the dependency's `exact:` requirement with `revision:` and the reviewed public candidate commit SHA; an unpublished version cannot resolve.

In an empty directory, run `swift package init --type library --name StableConsumer` and replace the generated `Package.swift` with the following.

```swift
// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "StableConsumer",
    platforms: [.macOS(.v14)],
    products: [.library(name: "StableConsumer", targets: ["StableConsumer"])],
    dependencies: [
        .package(url: "https://github.com/hiroakissh/StateObservationKit.git", exact: "1.0.0")
    ],
    targets: [
        .target(name: "StableConsumer", dependencies: [
            .product(name: "StateObservationKit", package: "StateObservationKit")
        ]),
        .testTarget(name: "StableConsumerTests", dependencies: ["StableConsumer"])
    ]
)
```

Put the Counter example below in `Sources/StableConsumer/StableConsumer.swift`, then run `swift package resolve` and `swift build -c release`.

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
