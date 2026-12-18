# 0.5.0-alpha.1 公開判定

**No-Go。** 検証候補は `4a25e49fb6e71a88af35c1fb7da662b73a38a29a`。アプリ性能の同条件比較・予算判定と、最終公開候補 SHA の必須 CI・独立レビューが揃うまで、VERSION 更新・タグ・GitHub Release を保留する。iPhone 実機は任意で未実施。公開契約の最終確認は後続の RC・Stable に残す。 [品質ゲート #35](https://github.com/hiroakissh/StateObservationKit/issues/35) · [公開判定 #47](https://github.com/hiroakissh/StateObservationKit/issues/47)

## Alpha 公開条件の範囲変更（2026-12-18）

メンテナー承認により、**フレーム時間・ヒッチの定量比較のみ**を `0.6.0-beta.1` の公開前へ移す。Alpha のリリースノートでは「描画は未測定」と明記し、ゼロ・合格・実機性能保証とは扱わない。iPhone 実機は任意のまま。担当はメンテナー。候補と純 SwiftUI 対照で同じ画面操作を揃え、macOS と iOS は別々に測定し、手法・予算をレビューして結果を #46 に記録する。#46 は開いたままとし、#47 では #46 の Alpha 対象部分だけを判定する。 [メンテナー決定 #47](https://github.com/hiroakissh/StateObservationKit/issues/47#issuecomment-7830538180) · [Beta の追跡 #46](https://github.com/hiroakissh/StateObservationKit/issues/46#issuecomment-7830540687)

追加計測候補 `22113be2e8f44389e172d0865cbf890a13630f0e` の iOS Simulator Release では、文字入力・画面遷移・セッション共有と分離を同条件で確認した。45秒の操作中の CPU 時間中央値は候補 5.687 秒、純 SwiftUI 5.645 秒（各3回、範囲は重複）。ライブ malloc は各1回の参考値であり、メモリ予算の合格を意味しない。Simulator の XCTest は画面操作に成功したが描画指標を返さず、macOS 記録は空き容量保護のため中断した。 [測定条件と結果 #46](https://github.com/hiroakissh/StateObservationKit/issues/46#issuecomment-7829630601)

**No-Go は維持。** 描画以外の性能予算と同条件の比較、導入体験、機能とライフサイクル・診断の契約は据え置く。公開候補 SHA の iOS Simulator Release 標準テストと同梱画面操作、macOS 検証、必須 CI、独立レビュー、重大な未解決なしを確認してから既存の VERSION・タグ・GitHub Release の手順へ進む。製品版 ÉCHO は独立。

## 現在の候補で確認したこと

- GitHub の候補 SHA への push で CI 5件と書式1件が成功。 [CI](https://github.com/hiroakissh/StateObservationKit/actions/runs/50190925644) · [Format](https://github.com/hiroakissh/StateObservationKit/actions/runs/50190925570)
- iPhone 18 Pro Simulator（iOS 27.2、arm64、Xcode 27.2）の Release 標準スイートは25件成功、任意計測4件省略、失敗0件。同梱 TimerApp の Sessions 画面テスト1件が成功し、A の共有、B の分離、画面離脱後の A の再編集、Close A 後の閉鎖表示と B の編集を確認した。 [操作手順](alpha-baseline.ja.md#同梱シナリオの再現)
- 初回導入は5工程。空の SwiftPM パッケージを初期化し、公開 Git の候補 SHA と製品・最低 OS をマニフェストに指定し、README の Counter を転記し、`updateCounter() == 1` のテストを追加し、依存解決・Release ビルド・テストを実行した。テストは1件成功。空行を除きマニフェスト16行、利用コード20行、テスト5行。 [導入手順](../../README.ja.md#swiftpm-で-alpha-候補を試す)
- Mac と Simulator の短時間比較は各構成50,000サンプル。同梱シナリオの CPU は候補1試行のみで性能合否に使わず、描画とライブ割当は欠測。 [計測結果と次の手順](alpha-baseline.ja.md#候補-4a25e49-の短時間比較) · [計測 #46](https://github.com/hiroakissh/StateObservationKit/issues/46)

## 以前の候補で確認したこと

以下は `d45722b1d5f6ecc46f4dcbaf6ed41de3eca9bb4f` の記録。

| 項目 | 結果 |
| --- | --- |
| GitHub CI | Release Governance、Swift 6.2 Linux、SwiftPM、Xcode、Example Build の5件が成功。 [CI](https://github.com/hiroakissh/StateObservationKit/actions/runs/50004095223) |
| 書式 | swift-format が成功。 [Format](https://github.com/hiroakissh/StateObservationKit/actions/runs/50004091807) |
| iOS Simulator | iPhone 18 Pro、iOS 27.2、arm64、Xcode 27.2、Release。23件成功、任意の負荷試験4件省略、失敗0件。 |
| Mac の同梱 Sessions | 2つのウインドウで、片側で変更した A がもう片側に反映され、B の値が保持された。編集側のウインドウを閉じても残った側で A を編集できた。Close A 後に Inspect A の `Session closed` を確認し、B の編集も成功した。 |

実装 PR は #50・#51・#53〜#59・#61〜#63・#69 がこの `develop` に含まれる。型と権限、再入・取消・容量、期限付き待機、構造化 Trace、旧 Runtime の除去、所有者の明示終了と解放を、それぞれの PR とテストで追跡する。先行の独立レビューでは、副作用を開始する順序と latest 置換時の因果 ID に所見があり、修正と回帰テストを反映した。最終の公開候補では対象 SHA のレビューを確認する。

## 過去の計測と残る証拠

- `131c3319` の物理 Mac Release で、各ケース50,000入力の短時間比較と、30分・6,820サイクルの合成ライフサイクル試行を別々に実施した。旧版は比較用に固定した公開タグ `0.4.0`。現在の公開版は `0.4.1`。 [計測 #59](https://github.com/hiroakissh/StateObservationKit/pull/59) · [0.4.1](https://github.com/hiroakissh/StateObservationKit/releases/tag/0.4.1)
- idle Task と保持量の Mac 合成計測は Runtime 候補 `cffe1bd` の記録。候補 SHA に対応する描画・CPU・保持量の比較と、既存目標に沿った性能予算の確定が残る。 [計測手順](alpha-baseline.ja.md#アイドル状態の保持量と-task) · [#63](https://github.com/hiroakissh/StateObservationKit/pull/63)
- 同梱シナリオの描画・CPU・保持量は、条件を揃えた Simulator の比較・回帰結果として扱う。macOS の結果と分け、候補 SHA、機種・OS、Xcode、Release 設定、操作区間、試行数を記録する。iPhone 実機の性能・消費電力は未測定。 [#43](https://github.com/hiroakissh/StateObservationKit/issues/43) · [#46](https://github.com/hiroakissh/StateObservationKit/issues/46)

同梱サンプルと再現可能な統合テストをライブラリ公開の証拠に使う。製品版 ÉCHO は採用先として独立して追跡する。 [同梱シナリオの手順](alpha-baseline.ja.md#同梱シナリオの再現)

## 次の判定

- **Alpha** は公開候補 SHA の Simulator Release 標準テスト・画面操作、既存の macOS 検証、性能・導入体験の証拠、必須 CI・独立レビューを揃えて再判定する。Go の場合は VERSION と develop → main の既存手順で公開する。タグ・公開済み GitHub Release と、公開後の振り返りを #47 に記録する。
- **Beta** は Alpha の実利用結果と設計との差を整理し、同梱シナリオの導入手順と性能を再検証する。
- **RC** は公開 API と挙動の契約を固定し、対象コミットの同梱シナリオを macOS と iOS Simulator の Release で再検証する。
- **Stable** は関連 PR のマージ、必須ゲート、レビューの指摘解消を確認する。公開済み 1.0.0 のタグと GitHub Release が揃った時点で完了とする。
