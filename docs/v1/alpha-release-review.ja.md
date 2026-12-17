# 0.5.0-alpha.1 公開判定

**No-Go。** 判定対象は `develop` の `d45722b1d5f6ecc46f4dcbaf6ed41de3eca9bb4f`。必須 CI、Simulator のテスト、Mac の複数ウインドウ操作は確認済み。物理 iPhone の操作と候補コミットのアプリ性能・導入体験の証拠が揃うまで、VERSION 更新・タグ・GitHub Release を保留する。公開契約の最終確認は後続の RC・Stable に残す。 [品質ゲート #35](https://github.com/hiroakissh/StateObservationKit/issues/35) · [公開判定 #47](https://github.com/hiroakissh/StateObservationKit/issues/47)

## 対象コミットで確認したこと

| 項目 | 結果 |
| --- | --- |
| GitHub CI | Release Governance、Swift 6.2 Linux、SwiftPM、Xcode、Example Build の5件が成功。 [CI](https://github.com/hiroakissh/StateObservationKit/actions/runs/50004095223) |
| 書式 | swift-format が成功。 [Format](https://github.com/hiroakissh/StateObservationKit/actions/runs/50004091807) |
| iOS Simulator | iPhone 18 Pro、iOS 27.2、arm64、Xcode 27.2、Release。23件成功、任意の負荷試験4件省略、失敗0件。 |
| Mac の同梱 Sessions | 2つのウインドウで、片側で変更した A がもう片側に反映され、B の値が保持された。編集側のウインドウを閉じても残った側で A を編集できた。Close A 後に Inspect A の `Session closed` を確認し、B の編集も成功した。 |

実装 PR は #50・#51・#53〜#59・#61〜#63・#69 がこの `develop` に含まれる。型と権限、再入・取消・容量、期限付き待機、構造化 Trace、旧 Runtime の除去、所有者の明示終了と解放を、それぞれの PR とテストで追跡する。先行の独立レビューでは、副作用を開始する順序と latest 置換時の因果 ID に所見があり、修正と回帰テストを反映した。最終の公開候補では対象 SHA のレビューを確認する。

## 過去の計測と残る証拠

- `131c3319` の物理 Mac Release で、各ケース50,000入力の短時間比較と、30分・6,820サイクルの合成ライフサイクル試行を別々に実施した。旧版は比較用に固定した公開タグ `0.4.0`。現在の公開版は `0.4.1`。 [計測 #59](https://github.com/hiroakissh/StateObservationKit/pull/59) · [0.4.1](https://github.com/hiroakissh/StateObservationKit/releases/tag/0.4.1)
- idle Task と保持量の Mac 合成計測は Runtime 候補 `cffe1bd` の記録。候補 SHA に対応する描画・CPU・保持量・導入体験の証拠と、既存目標に沿った性能予算の確定が残る。 [計測手順](alpha-baseline.ja.md#アイドル状態の保持量と-task) · [#63](https://github.com/hiroakissh/StateObservationKit/pull/63)
- 物理 iPhone の Release テスト、共有セッションの画面離脱と明示終了の実操作、実機での同梱シナリオの性能確認が残る。実機では SHA、OS、機種、ツールチェーン、Release 設定、試行数を記録する。 [#43](https://github.com/hiroakissh/StateObservationKit/issues/43) · [#46](https://github.com/hiroakissh/StateObservationKit/issues/46)

同梱サンプルと再現可能な統合テストをライブラリ公開の証拠に使う。製品版 ÉCHO は採用先として独立して追跡する。 [同梱シナリオの手順](alpha-baseline.ja.md#同梱シナリオの再現)

## 次の判定

- **Alpha** は残る実機・計測と、公開候補 SHA の必須 CI・独立レビューを揃えて再判定する。Go の場合は VERSION と develop → main の既存手順で公開する。タグ・公開済み GitHub Release と、公開後の振り返りを #47 に記録する。
- **Beta** は Alpha の実利用結果と設計との差を整理し、同梱シナリオの導入手順と性能を再検証する。
- **RC** は公開 API と挙動の契約を固定し、対象コミットの同梱シナリオを Apple 実機で再検証する。
- **Stable** は関連 PR のマージ、必須ゲート、レビューの指摘解消を確認する。公開済み 1.0.0 のタグと GitHub Release が揃った時点で完了とする。
