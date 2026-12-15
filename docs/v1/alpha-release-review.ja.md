# 0.5.0-alpha.1 公開判定

判定は No-Go。Foundation の統合契約と監査は [#48](https://github.com/hiroakissh/StateObservationKit/pull/48) と [#49](https://github.com/hiroakissh/StateObservationKit/pull/49) でマージ済み。Alpha は [#35](https://github.com/hiroakissh/StateObservationKit/issues/35) の必須条件を満たしていないため、VERSION 更新・タグ・GitHub Release を保留する。公開後の振り返りは実利用後に [#47](https://github.com/hiroakissh/StateObservationKit/issues/47) に記録する。

## 受入状況

| 項目 | 証拠と残作業 |
| --- | --- |
| 型・権限・同期遷移 | [#50](https://github.com/hiroakissh/StateObservationKit/pull/50)〜[#54](https://github.com/hiroakissh/StateObservationKit/pull/54)。正負のコンパイルケースと本番 Runtime と同じ TestMachine 経路を検証。[#61](https://github.com/hiroakissh/StateObservationKit/pull/61) で旧 Runtime を除去し、Timer とフォームを移行。Mac と iOS Simulator の証拠および独立レビューを PR に記録済み。統合候補の必須 CI と各変更のマージが残る。 |
| 競合・取消・容量・終了 | [#55](https://github.com/hiroakissh/StateObservationKit/pull/55) と [#58](https://github.com/hiroakissh/StateObservationKit/pull/58)。キーごとの実行中1＋待機最新1、容量拒否、遅延結果の隔離、終了後の拒否を検証。非協調サービスに対するテストの期限付き終了と、長時間条件での Task 数・保持メモリを確認する。 |
| SwiftUI と所有権 | [#56](https://github.com/hiroakissh/StateObservationKit/pull/56)。同型 A/B の分離と A を共有する二画面の経路がある。iPhone 実機で画面離脱・明示終了を確認し、実際の複数 Window で所有者を共有して動作を確認する。 |
| Trace・静的検査・CI | [#57](https://github.com/hiroakissh/StateObservationKit/pull/57) と [#58](https://github.com/hiroakissh/StateObservationKit/pull/58)。Trace の限定メタデータ・容量・因果関係、境界検査を追加。Linux で Python を入れた修正後の対象コミットに対し、必須チェックの完了を確認する。 |
| 性能・導入体験 | [#59](https://github.com/hiroakissh/StateObservationKit/pull/59) の [計測記録](alpha-baseline.ja.md)。物理 Mac の同期遷移は暫定目標内。シード付き入力の分離と、生成から明示終了・解放までの100回（各1万入力）を確認済み。30分操作、Trace OFF 時の idle Task、1,000 idle Machine の増分管理メモリ、描画・CPU、導入コード量の比較が残る。 |
| iPhone と ÉCHO | iOS Simulator では #43 時点の Release テスト45件が成功。iPhone 実機はロックによりテスト未起動。実際の ÉCHO の preview、写真切替と逆順結果、保存と undo/redo、export、AI 候補、画面横断は未実施。 |

同期受付と Effect の分離により、状態のテストをサービスの完了待ちと分離できた。独立レビューで、状態確定前の副作用起動と置換後の Trace 因果 ID に問題が見つかり、どちらも回帰テストを加えた。旧 Observation Runtime と新 Runtime の並存は API 選択と保守の負担だった。Alpha 候補の #61 で旧 Runtime と旧デバッグ補助を取り除き、固定した 0.4.0 の比較は別ビルドで再確認した。SwiftUI の再描画単位は対象画面の実測後に評価する。

## 独立レビュー

Codex の独立レビューは No-Go と判断した。旧 Runtime の除去と比較テストの再現性が競合する所見に対し、#59 で 0.4.0 に固定した別ビルドに分離した。計測ハーネスと対象 SHA を記録し、物理 Mac で候補3件と旧版1件の成功を確認した。再判定では最終候補 SHA を固定した Mac と iPhone の実測、および Simulator テストを記録する。

## PR の統合順と CI

0.4.1 は #52 として別に判定する。Alpha 側は #50 → #51 → #53 → #54 → #55 → #56 → #57 → #58 → #59 → #61 の依存順を使い、#60 に判定を記録する。初期の #51・#53〜#56 の対象ブランチは `codex/alpha-*`。当時の CI と書式検査の pull_request フィルターは `develop`、`main`、`feature/release-*` を対象にしていたため、これらの PR には個別の実行がない。Alpha 向けフィルターは #57 から入った。依存元がマージされた時点で対象 PR を `develop` 向けに切り替え、更新後の HEAD で必須 CI を確認する。統合候補の CI と、各 PR をマージする時点のチェックを記録する。

## Beta に持ち越す検証の準備

| 検証 | 実施条件と残す証拠 |
| --- | --- |
| ÉCHO の実運用 | 実プロジェクトで対象機能、アプリとパッケージの SHA、計測に使用できる入力を確定する。写真切替と逆順の結果、保存成功・失敗、undo/redo、export、AI 候補、画面横断を実行し、30分操作と結果の照合を記録する。現行の受入は #46 と #47 で追跡する。 |
| Apple と複数 Window | Mac、Simulator、iPhone 実機を区別する。Release の対象 SHA と OS、Xcode、機種を記録し、A/B の分離、A を共有する二画面、View 離脱後の生存、明示終了後の遅延結果を確認する。現行の受入は #43 と #46 で追跡する。 |
| 性能と導入体験 | 同じ機能・入力・計測区間を使い、ウォームアップ条件、サンプル数、変更行、導入手順、CPU・描画・保持メモリ・idle Task を記録する。保持量と Task は生成前、1,000個生成後、全終了後を区別する。未確定の予算は実測と独立レビューを経て #35 に反映する。 |
| 後続 Issue | Alpha の実利用で見つかった問題を再現手順と証拠に結び付ける。#43・#46・#47 の既存条件は同じ Issue で追跡し、実利用から生まれた独立した変更だけに後続 Issue を作成する。 |

## 次の判定

- **Alpha** は対象 PR の順次マージ、必須 CI、受入証拠と独立レビューを確認して再判定する。Go の場合は VERSION と develop → main の既存手順で公開し、自動タグと GitHub Release を確認する。
- **Beta** は Alpha の実利用で見つけた問題と設計との差を整理し、保持メモリ・描画・導入手順を再検証する。ÉCHO の代表機能と複数 Window の結果を計画へ反映する。
- **RC** は公開 API と挙動の契約を固定し、対象コミットを Apple 実機と実際の ÉCHO で再検証する。OS・ツールチェーン・Release 設定・サンプル数と、性能予算の根拠を記録する。
- **Stable** は全必須ゲート、レビュー指摘の解消、関連 PR のマージを確かめてから正式公開する。公開済みの 1.0.0 タグと GitHub Release が揃った時点で完了とする。
