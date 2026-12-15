# Alpha の TestMachine

[#41](https://github.com/hiroakissh/StateObservationKit/issues/41) · [統合契約](contract.ja.md)

`StateObservationKitTesting` の TestMachine は本番の `Machine` を保持し、Intent ごとに受付前の状態、型付き receipt、受付直後の状態を返す。別の reducer や実行時経路は持たず、画面が使う同一の Machine を渡せる。同期検証に待ち時間は不要。

非同期 Effect を扱う場合は、Service の明示的な開始・完了信号を使う設計とする。receipt は受付と状態確定の証拠で、Service の完了証拠として流用しない。制御可能な Service は #42 の競合テストで使用し、開始のタイムアウトを XCTest が診断します。`waitForEffects()` は制御下の Service を解放したあとに使います。Service が終了しなければ drain も終了しないため、非協調 Service を含めた期限付き drain は今後の受入に残します。
