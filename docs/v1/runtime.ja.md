# Alpha の同期 Runtime

[#40](https://github.com/hiroakissh/StateObservationKit/issues/40) · [統合契約](contract.ja.md)

`Machine` は MainActor 上で状態と終了を所有し、`session()` は観測と Intent 送信だけを許す非所有ハンドルを返します。複数画面で同一所有者のハンドルを共有でき、個々の View がハンドルを破棄しても別の画面や所有者に影響しません。所有者の解放後は状態を取得できず、入力は閉鎖として返ります。弱参照の解消は Observation で通知されないため、画面が残り得る所有者は解放前に明示的に `close()` を呼びます。

`send` は同期的に状態を確定し、型付き receipt を返します。同期 Output の配信前に状態を確定し、同じ Machine への再入は拒否します。Output の宛先がないときは状態を更新しません。Effect 設定が未指定、または容量が満杯の場合は受付を拒否します。スケジューリングと遅延結果の扱いは [Effect 設計](effects.ja.md) を参照してください。所有者の `close` は通知中に拒否されるため、その通知の後に再度呼びます。

同型 A/B の隔離、A の共有ハンドル、画面離脱相当の破棄、明示終了は Runtime テストで検証します。実際の SwiftUI 画面と複数 Window、閉鎖後の遅延 Event は #42・#43 で別に検証します。Alpha 候補では旧 Runtime と旧テスト補助を取り除き、Timer とフォームを `Machine` に移しました。公開モジュールから旧 Runtime を import できないことをコンパイル失敗 fixture で検証します。
