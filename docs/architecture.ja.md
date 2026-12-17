# アーキテクチャ

[English](architecture.md) · [1.0 統合契約](v1/contract.ja.md) · [利用方法](usage.md)

View は状態を観測し、ユーザー操作を Intent に変換します。機能単位の `Machine` が MainActor 上で状態と終了を所有します。画面は `MachineSession` を通じて状態を読み、Intent を送ります。画面を跨いで同じセッションを利用できます。

| 要素 | 責務 |
| --- | --- |
| `MachineDefinition` | 状態と Intent・Event を受け取り、純粋な同期遷移を定義する |
| `Machine` | 入力の受付、状態の確定、Effect の予約と Output の配信、明示終了を行う |
| `MachineSession` | 状態の読み取りと Intent 送信を許可する |
| UseCase・Service | プロトコルの境界を通して外部操作を行い、Effect の結果を内部 Event で返す |
| `TestMachine` | 本番 Runtime を使って入力前後の状態と receipt を比較する |

`send` の receipt は受付結果です。Effect には実行と待機の上限があります。内部 Event は MainActor に戻り、通常の遷移規則を通ります。画面が残っている状態で機能を終了するときは、所有者が `close()` を呼びます。

依存方向は View → 機能の Machine → UseCase・Domain です。Infrastructure は Service プロトコルを実装し、アプリの組み立て箇所で注入します。Trace の記録は既定で無効です。診断が必要な箇所で明示的に設定します。

[同期受付とセッション](v1/runtime.ja.md) · [Effect の上限・取消](v1/effects.ja.md) · [SwiftUI](v1/swiftui.ja.md) · [Trace](v1/trace.ja.md) · [テスト](v1/testing.ja.md)
