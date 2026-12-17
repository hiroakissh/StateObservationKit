# Alpha の TestMachine

[#41](https://github.com/hiroakissh/StateObservationKit/issues/41) · [統合契約](contract.ja.md)

`StateObservationKitTesting` の TestMachine は本番の `Machine` を保持し、Intent ごとに受付前の状態、型付き receipt、受付直後の状態を返す。別の reducer や実行時経路は持たず、画面が使う同一の Machine を渡せる。同期検証に待ち時間は不要。

非同期 Effect を扱う場合は、Service の明示的な開始・完了信号を使う設計とする。receipt は受付と状態確定の証拠で、Service の完了証拠として流用しない。制御可能な Service は #42 の競合テストで使用し、開始のタイムアウトを XCTest が診断します。`waitForEffects()` は制御下の Service を解放したあとに使います。応答しない Service を含むシナリオでは `waitForEffects(until:)` を使い、`.idle`、`.timedOut`、`.cancelled` を区別します。期限切れや待機側の取消はテスト側の待機だけを終了し、Machine と Service の実行は続きます。呼出し時点で idle なら、期限の時刻に達していても `.idle` を返します。シナリオ終了時は制御している Service を解放し、所有者を閉じます。

```swift
let deadline = ContinuousClock.now.advanced(by: .seconds(2))
let outcome = await testMachine.waitForEffects(until: deadline)
XCTAssertEqual(outcome, .idle)
```

Swift の継続で停止した Service を解放せずに期限を超える回帰テストがあります。そこで `.timedOut` が返った後、Service を解放し、正常な完了と状態の反映を確認します。
