# StateObservationKit

> **公開前準備稿 / HOLD。** 1.0.0 は未公開です。現在の安定版は 0.4.1。macOS 描画定量ゲートは未完了です。

[English](README.md) | [Roadmap](ROADMAP.md) | [ロードマップ](ROADMAP.ja.md) | [Architecture](docs/architecture.md) | [アーキテクチャ](docs/architecture.ja.md) | [Release Workflow](docs/release_workflow.md) | [リリース運用](docs/release_workflow.ja.md)

StateObservationKit は、SwiftUI 向けに型付きの状態遷移と副作用の受付を提供する Swift パッケージです。1.0.0 の正式公開時から Runtime と Testing ライブラリのソースおよび文書化した挙動の互換性契約を開始します。対象範囲と計測上の制約は [1.0.0 リリースノート](docs/releases/1.0.0.md) と [互換性契約](docs/v1/contract.ja.md) を参照してください。

## SwiftPM で導入する

現在公開中の安定版 0.4.1 の API は [0.4.1 の README](https://github.com/hiroakissh/StateObservationKit/blob/0.4.1/README.ja.md) を参照してください。[1.0.0-rc.1 リリース](https://github.com/hiroakissh/StateObservationKit/releases/tag/1.0.0-rc.1) は一つ前のプレリリースです。

以下のマニフェストの exact バージョンは、`1.0.0` のタグと GitHub Release の公開後にのみ使用してください。公開前は依存指定の `exact:` を `revision:` に替えて、レビュー済みの公開候補コミット SHA を指定します。未公開のバージョンは解決できません。

空のディレクトリで `swift package init --type library --name StableConsumer` を実行し、生成された `Package.swift` を次の内容に置き換えます。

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

下の Counter を `Sources/StableConsumer/StableConsumer.swift` に置き、`swift package resolve` と `swift build -c release` を実行します。

## 使い方

`MachineDefinition` で状態と入力を定義します。公開入力は Intent、サービスからの内部入力は Event です。`Machine` が MainActor 上で状態と終了を管理し、`MachineSession` を渡された View が状態を観測して Intent を送ります。`send` は同期的に受付結果を返し、Effect の結果は後から内部 Event として届きます。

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

## Architecture Comparison（MVVM / TCA / StateObservationKit）

「MVVM の言い換えなのか」「TCA と何が違うのか」を判断しやすいよう、比較の要点を先に示します。

| Architecture | Design Center | 特徴 |
| --- | --- | --- |
| MVVM | ViewModel | 始めやすいが責務が集中しやすい |
| TCA | Reducer / Store | 一貫性は高いが概念・ボイラープレートが増えやすい |
| StateObservationKit | Machine / MachineDefinition | 状態遷移を明示し、軽量に設計を実装へ写像しやすい |

詳しい比較（図・使い分け・哲学の違い）は [アーキテクチャ比較](docs/architecture_comparison.ja.md) を参照してください。

## サンプルと検証

- [Timer・フォーム・共有セッションのサンプル](Examples/TimerApp/README.md) を `swift run StateObservationKitTimerExample` で起動できます。
- 本番コードは `StateObservationKit`、テストは必要に応じて `StateObservationKitTesting` の `TestMachine` を使います。
- [利用方法](docs/usage.md)、[設計](docs/architecture.ja.md)、[1.0 統合契約](docs/v1/contract.ja.md)。
- 標準検証は `./scripts/validate.sh`、サンプルのビルドは `make build-examples`。

Swift 6.2 以降、iOS 17 以降、macOS 14 以降が対象です。

## ライセンス

[LICENSE](LICENSE) を参照してください。
