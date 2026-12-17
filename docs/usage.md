# 利用方法

[README のカウンター](../README.ja.md#使い方) のように、状態を値型で表し、`MachineDefinition.transition(from:on:)` で `.commit`、`.stay`、`.reject` を返します。アプリの機能単位で `Machine` を組み立て、画面には `session()` を渡します。View は状態を観測し、操作を Intent として送ります。

- `canSend` は現在の受付可否です。`send` の receipt で実際の受付結果を確認します。
- SwiftUI の入力欄は `session.binding` で値を読み、Intent を送ります。[フォームの実装](../Examples/TimerApp/FormSubmissionView.swift)。
- サービスはプロトコルで注入し、`MachineEffectConfiguration` に実行枠と実行関数を渡します。結果は内部 Event に変換します。[Effect の設計](v1/effects.ja.md)。
- 同じ機能を使う画面はセッションを共有できます。画面が残る場合は、所有者を手放す前に `close()` を呼びます。[セッションの実装](../Examples/TimerApp/SessionWorkspace.swift)。
- テストでは `TestMachine` で本番と同じ遷移を実行し、非同期処理は制御可能な Service に差し替えます。[テストと完了信号](v1/testing.ja.md)。

macOS で `swift run StateObservationKitTimerExample` を実行すると Timer、フォーム、共有セッションを確認できます。
