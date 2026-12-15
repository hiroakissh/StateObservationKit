# Alpha パッケージ構成と検証

[#38](https://github.com/hiroakissh/StateObservationKit/issues/38) · [統合契約](contract.ja.md)

- Swift Tools 6.2 で全ターゲットを Swift 6 language mode にする。最低候補は Swift 6.2 系で、CI では公式 Linux コンテナの 6.2.3 を使う。Apple 側は CI に実際の Swift・Xcode バージョンを記録する。
- iOS 17 / macOS 14 を manifest の下限に指定する。コンパイル上の指定と端末での動作証拠は別にする。
- Production は単一の `StateObservationKit` target。テスト・プレビューが使う補助 API は `StateObservationKitTesting` へ一方向に分離する。単体テストは両モジュールを利用し、Timer サンプルは Production だけに依存する。
- 旧 Transition Runtime が型として参照する recorder は Production に残し、旧 Runtime を廃止する #40 で依存ごと取り除く。旧 Mock の役割は #41 の本番 Runtime を使う TestMachine で再評価する。
- `./scripts/validate.sh`、`./scripts/build_examples.sh` が入口。Linux は Production と Testing の公開ライブラリをビルドする。サンプルの SwiftUI executable は macOS の検証対象。
- 現行 macOS で33件と厳格並行性ビルドを確認した。最低 Swift の検証結果はPRの Linux CI、Apple実機の結果は後続Issueに記録する。ローカルSDKによる最低deployment指定のコンパイルだけでは最低OS上の動作を証明しない。
