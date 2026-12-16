# Alpha の同期 Runtime

[#40](https://github.com/hiroakissh/StateObservationKit/issues/40) · [統合契約](contract.ja.md)

`Machine` は MainActor 上で状態と終了を所有し、`session()` は観測と Intent 送信だけを許す非所有ハンドルを返します。複数画面で同一所有者のハンドルを共有でき、個々の View がハンドルを破棄しても別の画面や所有者に影響しません。所有者の解放後は状態を取得できず、入力は閉鎖として返ります。弱参照の解消は Observation で通知されないため、画面が残り得る所有者は解放前に明示的に `close()` を呼びます。

`send` は同期的に状態を確定し、型付き receipt を返します。同期 Output の配信前に状態を確定し、同じ Machine への再入は拒否します。Output の宛先がないときは状態を更新しません。Effect 設定が未指定、または容量が満杯の場合は受付を拒否します。スケジューリングと遅延結果の扱いは [Effect 設計](effects.ja.md) を参照してください。所有者の `close` は通知中に拒否されるため、その通知の後に再度呼びます。

同型 A/B の隔離、A の共有ハンドル、画面離脱相当の破棄、明示終了は Runtime テストで検証します。実際の SwiftUI 画面と複数 Window、閉鎖後の遅延 Event は #42・#43 で別に検証します。Alpha 候補では旧 Runtime と旧テスト補助を取り除き、Timer とフォームを `Machine` に移しました。公開モジュールから旧 Runtime を import できないことをコンパイル失敗 fixture で検証します。

## 型付き Output の機能間配送

アプリの組み立て箇所で、送信元の Output を受信機能の Intent に変換します。[連携テスト](../../Tests/StateObservationKitTests/MachineCompositionTests.swift) では Counter と Journal の定義が互いを参照せず、配送時に組み立て側が Journal の receipt を確認します。Counter の `canSend` は通知しません。この例では、`commit` のコールバックから更新後の状態を参照でき、`stay` のコールバックから現在の状態を参照できます。

宛先が閉じていれば Journal は `.closed` を返し、状態を維持します。Counter の確定結果と Journal の受付結果はそれぞれの Machine が返します。複数機能の永続処理をまとめて確定する必要がある場合は、アプリ側の Service が整合性を管理します。送信元を閉じた後の Intent は Output を発行しません。
