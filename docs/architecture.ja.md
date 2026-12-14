# アーキテクチャ

[English](architecture.md) | [README](../README.ja.md) | [ロードマップ](../ROADMAP.ja.md)

StateObservationKit は、SwiftUI プロジェクトにおける Application layer のためのステートマシンライブラリとして設計されています。アプリケーション全体を支配するフレームワークになることは目指しておらず、単一のプロジェクト構成を強制もしません。役割は明確です。状態遷移を協調し、状態を UI に公開し、副作用の境界をはっきり保つことです。

## アーキテクチャモデル

核となるモデルは意図的に小さく保ちます。

```text
Current State + Intent
          ↓
      Transition
          ↓
      Next State
```

現在の API では、アーキテクチャ上の `Intent` は `Action` として表現されています。
この文書では、設計概念の説明には `Intent` を使い、current public API の説明には `Action` / `ActionType` を使います。

| 概念 | 現在の API | 役割 |
| --- | --- | --- |
| State | `StateType` | 現在のアプリケーション状態を表す |
| Intent | `ActionType` | ユーザーまたはシステムからの入力を表す |
| Transition | `TransitionType` | 意味のある状態変化と必要なら副作用を定義する |
| Machine | `TransitionDrivenStateMachine` / `ObservationDrivenStateMachine` | 入力を解釈し、状態変化を確定する |

## レイヤー上の位置づけ

StateObservationKit は Application layer に置くことを想定しています。

```text
View
 ↓
Application State Machine
 ↓
UseCase / Domain
 ↓
Infrastructure
```

この配置には意図があります。

- View は状態を描画し、入力を送る
- StateMachine はフローを制御し、遷移判断を行う
- UseCase や Domain service は業務処理を実行する
- Infrastructure は I/O、永続化、ネットワーク、プラットフォーム API を扱う

## レイヤーごとの責務

| レイヤー | 責務 | 主な要素 |
| --- | --- | --- |
| UI / View | 状態の描画と入力送出 | SwiftUI View、Binding、Navigation trigger |
| Application State Machine | 状態遷移とワークフローの制御 | `TransitionDrivenStateMachine`、`ObservationDrivenStateMachine` |
| UseCase / Domain | ビジネスルールと業務処理の実行 | UseCase、Domain service、Entity、Validation rule |
| Infrastructure | 外部世界との接続 | Repository、API client、Storage、Clock、System service |

Clean Architecture の解釈を 1 つに固定するつもりはありません。UseCase を Application layer に置くチームもあれば、Domain とより明確に分離するチームもあります。重要なのは、StateMachine 自体が Infrastructure の境界を直接背負わないことです。

## 2 つの Machine スタイル

| 種別 | 向いている場面 | 特徴 |
| --- | --- | --- |
| `TransitionDrivenStateMachine` | 明示的なオーケストレーションと業務フロー制御 | 型付き遷移、任意の async effect、無効遷移ハンドリング |
| `ObservationDrivenStateMachine` | SwiftUI 向け状態公開とリアクティブ更新 | Observation フレンドリーな状態公開、Reducer の逐次実行、`@Bindable` 連携 |

両方のスタイルで同じドメインモデルを共有できます。必要な構造の強さに応じて選べるようにすることが、このパッケージの狙いです。

## 現在の Dispatch Semantics

### `TransitionDrivenStateMachine`

- Actor が受け付けた順に、follow-up まで直列実行します。Effect 内で同じ Machine の dispatch 完了を待つと相互待ちになるため、次の Action を返してください。待機中や確定直前にキャンセルを検出すると CancellationError を投げ、確定済みの遷移は維持します。
- 現在の `(state, action)` から遷移を解決し、一致しない場合は `TransitionDispatchError.invalidTransition` を投げます。
- `effect` は状態確定の前に実行されます。
- `effect` が失敗した場合、現在の状態は維持されます。
- follow-up の `Action` は、現在の遷移を確定したあとにのみ適用されます。

### `ObservationDrivenStateMachine`

- 呼び出し元の Task をキャンセルしても、受付済みの Reducer は実行を続け、send は結果を待ちます。Machine 解放後も処理は続きますが、状態は公開されません。
- `dispatch(_:)` は入力を受け取ると即座に戻ります。
- `send(_:)` は同じ順序付き Reducer キュー上で、確定した state を待機します。
- Reducer 実行は内部で逐次化され、`dispatch(_:)` と `send(_:)` の呼び出し順を保ちます。
- 新しい状態は各 Reducer 実行の完了後に MainActor 上で公開されます。
- `dispatch(_:)` は fire-and-forget として扱い、明示的な完了点が必要な場合は `send(_:)` を使います。

## 統合ルール

### 1. 状態変更は `dispatch(_:)` を通す

状態変更は Machine の境界を通して行います。これにより、遷移の観測、テスト、追跡が容易になります。

### 2. 副作用は UseCase に委譲する

StateMachine は「いつ処理を走らせるか」を決めますが、外部とのやり取り自体は UseCase、Service、Repository の背後に置きます。

### 3. 依存は抽象を通して注入する

Machine から具体的な Infrastructure 実装を直接参照するのではなく、Protocol や Environment struct を使います。

```swift
struct PlayerEnvironment {
    let audioService: AudioServiceProtocol
}
```

### 4. 必要なら UI projection を分離する

UI 向けの整形や選択状態が Domain 寄りの state を汚し始めたら、presentation projection を追加します。

```text
Domain State
   ↓
Presentation Projection
   ↓
SwiftUI View
```

実装上は `machine.project { ... }` のように、View 専用の派生表現をその場で構成できます。

### 5. テストダブルはプロトコル経由で扱う

`ObservationStateMachineType` と `ObservationDrivenStateMachineMock` を使うことで、UI やアプリケーションコードは具体的な実行時挙動ではなく抽象に依存できます。

- ScreenModel や application layer の wrapper は、注入境界で `Machine: ObservationStateMachineType` を受け、具象 `ObservationDrivenStateMachine` の生成は edge に寄せます。
- `ObservationDrivenStateMachineMock` は `dispatch(_:)` / `send(_:)` の表面 API を揃えつつ、Reducer を同期実行して決定的な state assertion を可能にします。
- Reducer queue の順序保証や completion semantics を検証したい場合は実機の `ObservationDrivenStateMachine` を使い、preview・Reducer 単体テスト・orchestration テストでは mock を使います。

## Observation の観測性

`ObservationDrivenStateMachine` は、状態変更の経路を変えずに Action lifecycle を観測できます。

```text
enqueued
   ↓
started
   ↓
committed / rejected
```

- `ObservationTraceRecorder` は全イベントと commit 済み state sequence を順序付きで保持します。
- `ObservationTraceLogger` は print、OS unified logging、アプリ側のログ基盤へ接続できます。
- `ObservationDebugOverlay` は開発時に state、last Action、phase、pending 数を SwiftUI へ表示します。

観測イベントは MainActor 上で reducer queue の完了点と同じ順序で発火します。ログや表示は状態を変更せず、順序保証を壊さない軽量な sink として扱ってください。

## SwiftUI エルゴノミクス

StateObservationKit は、プラットフォームが許す範囲で SwiftUI-first を意識しています。

- 利用可能な環境では Observation を使う
- `@Bindable` で扱いやすい構造を保つ
- `machine.canSend(_:)` で操作可能性を UI に公開する
- `machine.binding(_:send:)` で値更新を Action に戻せるようにする
- View での state access を単純に保つ
- Reducer 実行を逐次化して順序を保証する

目標は、名前だけ変えた ViewModel パターンを作ることではありません。View が state を直接観測でき、明示的な入力を受け付ける Machine を自然に扱えるようにすることです。

## オンボーディング導線とサンプル構成

思想型 OSS として、文書は次の順で理解できることを重視します。

1. 思想（なぜ必要か）
2. 図（どう責務分離するか）
3. 具体例（どう遷移を表現するか）
4. 導入理由（なぜこのトレードオフか）

README と architecture 文書はこの導線で整合し、新規利用者が概念とコードを対応づけやすい状態を保ちます。

サンプルアプリは機能量よりも「推奨アーキテクチャを教える構成」を優先します。

- TodoApp: 基本遷移モデルと入力境界
- ChatApp: 非同期 effect、順序保証、失敗ハンドリング
- PlayerApp: `canSend(_:)`、projection、SwiftUI ergonomics

全サンプルで依存方向（`View -> StateMachine -> UseCase / Domain -> Infrastructure`）を明示し、View 層からの直接 state mutation は避けます。

## このプロジェクトが避けるもの

StateObservationKit は、意図的に次を避けます。

- 重いフレームワーク儀式
- 見えにくい制御フロー
- 強制的なアーキテクチャロックイン
- 基本的な状態変化に対する巨大な Macro や DSL

これにより、MVVM より明示的な状態管理を求めつつ、フルスタックなフレームワーク群までは望まないチームにとって、現実的な選択肢になります。

## ロードマップとの関係

現在のアーキテクチャは基礎線です。ロードマップではこれを次の 4 方向に拡張していきます。

- 概念ドキュメントの強化と API 安定化
- Clean Architecture 統合と依存注入の改善
- SwiftUI エルゴノミクスと intent availability の改善
- transition recording や debugging utilities などの本番運用支援

Q1 の安定化フェーズでは、ロードマップを目標方向、README と tests を current public contract の参照先として扱ってください。
両者に差異がある場合、その差分は計画された migration work として扱います。

詳細は [ROADMAP.ja.md](../ROADMAP.ja.md) を参照してください。
