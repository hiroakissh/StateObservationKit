# Alpha の Effect

[#42](https://github.com/hiroakissh/StateObservationKit/issues/42) · [統合契約](contract.ja.md)

`MachineEffectConfiguration` は実行・待機の上限、Effect を走らせる `@Sendable` 関数と並行実行ポリシーを受け取ります。同期 `send` は状態確定の前に slot の容量を判定し、再入を拒否したまま確定と予約を終えます。Task の開始や前の Task への取消通知は確定後に行います。予約できない入力は状態を変更しません。Service は MainActor の外で実行され、結果は MainActor 上で内部 Event になります。

`run` は実行枠がなければ拒否します。並行する `run` の Event は、開始順ではなく MainActor の完了受付順で処理します。`latest(key)` は、同じキーで実行中一件・待機最新一件を許します。待機済みの入力を置換し、実行中の Task に取消を伝えます。実行中の処理が終了するまで置換タスクを開始せず、置換された Task の結果を State に適用しません。Machine 閉鎖時は待機を破棄し、実行中の処理を取り消し、後から到着する結果を無視します。

取消は協調的です。外部ストレージに已に書き込まれた内容を取り消すわけではありません。完了不明時の照合や複数 Machine にまたがる容量制御は Service とアプリの責務です。実行スロットの既定値は設定せず、呼出し側が上限を指定します。制御されたテストは置換と拒否、遅延結果、失敗結果を検証します。性能閾値は #46 で測定します。
