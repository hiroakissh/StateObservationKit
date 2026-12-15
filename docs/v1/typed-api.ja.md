# Alpha の型付き遷移

[#39](https://github.com/hiroakissh/StateObservationKit/issues/39) · [統合契約](contract.ja.md)

外部の要求を `Intent`、Effect の結果を `Event` として列挙します。`MachineDefinition.transition` は値を評価し、新しい状態の提案を返す同期関数です。I/O は Effect handler の責務です。値型の検査には型システムとレビューを使います。

```swift
import StateObservationKit

struct Counter: MachineDefinition {
    enum Intent: Sendable { case increment }

    func transition(
        from state: Int,
        on input: MachineInput<Intent, Never>
    ) -> MachineDecision<Int, Never, Never, Never> {
        switch input {
        case .intent(.increment):
            .commit(state + 1)
        }
    }
}
```

現在の提案は一遷移につき optional Effect と Output をそれぞれ一個まで表現します。複数必要な場合の一般化は #42 で実例を確認して判断します。stay は状態を更新せず Effect・Output を返せます。reject は型付き理由だけを持ちます。これは提案の型で、ランタイムの実行権限や容量確保は #40／#42 の責務です。公開 send に内部 Event を渡せないこと、`canSend` が容量を予約しないことは Runtime のコンパイル・動作検証で扱います。
