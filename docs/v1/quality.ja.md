# Alpha の静的検査

[#44](https://github.com/hiroakissh/StateObservationKit/issues/44) · [統合契約](contract.ja.md)

`./scripts/validate.sh` が Swift テスト、厳格並行性ビルド、コンパイル正負 fixture、SPM 依存グラフと安全性検査の入口。GitHubでは SwiftPM 検証で同じ入口を使い、swift-format は別の必須チェックとして残す。Alpha の積み重ねPRにも同じCIを起動する。既存の必須 SwiftPM チェックが最低 Swift の Linux ジョブを待ち、その結果が成功以外なら失敗するため、最低ツールチェーンの失敗がマージ条件に反映される。

検査スクリプトは manifest の構造と既知のSwift構文を調べる。Compiler と独立レビューを併用し、文字列検査だけで純粋性や機密性を保証しない。旧APIで残る3件の `@unchecked Sendable` はロックで保護する recorder に限って宣言単位で記録し、旧Runtime除去時に削除する。例外追加や検査弱体化は、理由、対象、期限、代替検証をPRに明記して独立レビューする。

## 利用側の変更テンプレート

- 機能定義、状態と権限、失敗時に保持する値。
- Service と依存の向き、Effect 容量、永続化結果の照合。
- 正負のコンパイル例、競合とキャンセル、Trace に渡す安全なラベル。
- テスト環境、ツールチェーン、実機とシミュレータの区別、例外と期限、判定結果。
