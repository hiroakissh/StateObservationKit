# Architecture

[日本語](architecture.ja.md) · [1.0 contract](v1/contract.ja.md) · [Runnable examples](../Examples/TimerApp/README.md)

Views observe state and express user actions as intents. A feature-level `Machine` owns state and lifecycle on the main actor. A `MachineSession` gives views read and intent permissions. Multiple views can share the same session.

| Component | Responsibility |
| --- | --- |
| `MachineDefinition` | Defines pure, synchronous transitions from state, intents, and internal events |
| `Machine` | Admits inputs, commits state, reserves effects, delivers outputs, and closes the feature |
| `MachineSession` | Reads state and sends intents |
| Use case or service | Runs external work through a protocol boundary and returns an internal event to the effect |
| `TestMachine` | Uses the production runtime to compare state before and after a receipt |

`send` returns an admission receipt. Effects have bounded execution and waiting capacity. Internal events return to the main actor and run through the transition definition. If a consumer can outlive its owner, the owner explicitly calls `close()` before release.

The dependency direction is View → feature Machine → Use Case or Domain. Infrastructure implements service protocols and is injected at the application boundary. Trace is off by default and can be enabled at that boundary.

[Runtime](v1/runtime.ja.md) · [Effects](v1/effects.ja.md) · [SwiftUI](v1/swiftui.ja.md) · [Trace](v1/trace.ja.md) · [Testing](v1/testing.ja.md)
