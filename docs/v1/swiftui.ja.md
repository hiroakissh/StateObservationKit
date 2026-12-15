# Alpha の SwiftUI セッション

[#43](https://github.com/hiroakissh/StateObservationKit/issues/43) · [同期 Runtime](runtime.ja.md)

Timer サンプルの Sessions タブでは、ルートが同型の Machine A/B を個別に所有します。「Edit A」「Inspect A」は同じ A を監視し、「Edit B」は別の B に入力します。各子画面には `MachineSession` だけを渡します。画面から戻っても所有者は残り、終了はルートの Close ボタンで明示します。

Binding は state を読み取り、編集を Intent に変換します。画面がセッションを失ったときの読み取り値は利用側が指定します。閉じた Machine への書き込みは拒否されます。遅れて返る Effect の隔離は #42 のテストで検証します。

ローカルの macOS ゲートは `./scripts/validate.sh` と `./scripts/build_examples.sh`。Binding の書き込みと、Aを共有する二つの利用者とBの状態隔離を回帰テストします。iOS Simulator のテストは実機の代用にしません。
