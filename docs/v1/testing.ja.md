# Alpha の TestMachine

[#41](https://github.com/hiroakissh/StateObservationKit/issues/41) · [統合契約](contract.ja.md)

`StateObservationKitTesting` の TestMachine は本番の `Machine` を保持し、Intent ごとに受付前の状態、型付き receipt、受付直後の状態を返す。別の reducer や実行時経路は持たず、画面が使う同一の Machine を渡せる。同期検証に待ち時間は不要。

非同期 Effect を扱う場合は、Service の明示的な開始・完了信号を使う設計とする。receipt は受付と状態確定の証拠で、Service の完了証拠として流用しない。制御可能な Service、競合、時間切れの診断は #42 と合わせて検証するまで #41 の受入を完了としない。
