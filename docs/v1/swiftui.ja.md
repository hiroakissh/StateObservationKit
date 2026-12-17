# Alpha の SwiftUI セッション

[#43](https://github.com/hiroakissh/StateObservationKit/issues/43) · [同期 Runtime](runtime.ja.md)

Timer サンプルの Sessions タブでは、App が同型の Machine A/B を個別に所有し、同じ所有者を各 Window に渡します。Sessions の一覧には両方のタイトルを同時に表示します。「Edit A」「Inspect A」は同じ A を監視し、「Edit B」は別の B に入力します。各子画面には `MachineSession` だけを渡します。画面から戻っても所有者は残り、終了は Sessions の Close ボタンで明示します。macOS で新規ウインドウを開き、片方で A を編集すると両方の一覧で A が更新され、B は維持される構成です。

Binding は state を読み取り、編集を Intent に変換します。画面がセッションを失ったときの読み取り値は利用側が指定します。閉じた Machine への書き込みは拒否されます。遅れて返る Effect の隔離は #42 のテストで検証します。

ローカルの macOS ゲートは `./scripts/validate.sh` と `./scripts/build_examples.sh`。Binding の書き込みと、Aを共有する二つの利用者とBの状態隔離を回帰テストします。iOS の公開判定では、同じ候補 SHA の Simulator Release で標準テストと同梱サンプルの画面操作を確認します。iPhone 実機での確認は任意です。
