# 1.0.0 Stable 検証記録

**macOS・iOS Simulator のネイティブ描画定量結果は未計測（UNMEASURED）。** 2026-12-28 08:52 JST のメンテナー決定により、Mac の描画定量比較のみを 1.0.1 公開前の必須ゲートに移す。[#46](https://github.com/hiroakissh/StateObservationKit/issues/46) は未完了として追跡し、欠測を合格扱いしない。1.0.0 の他の条件は [#68](https://github.com/hiroakissh/StateObservationKit/issues/68) / [#35](https://github.com/hiroakissh/StateObservationKit/issues/35) に従い維持する。最終候補 SHA の必須 CI、独立／Codex レビュー、公開 Git 導入、通常マージと正式公開の確認は別のゲートであり、最終判断は #68 と PR で記録する。

## 起点・互換性
RC 公開コミット `4c036a21f5fadc23480d5a986500a5ebf56951ca`、tree `ef580f77a41eb845d7b6f728e187fb5d3ca79239`。RC 公開後の新規外部利用側 Release build / README Counter 1件成功を [#67](https://github.com/hiroakissh/StateObservationKit/issues/67#issuecomment-8127894566) で確認した。[RC 検証記録](rc-release-review.ja.md) は API 比較・実測候補と公開後照合の証拠。Stable の公開面は [統合契約](contract.ja.md) に従う。Source と文書化された Behavior が対象、ABI と旧0.x の互換層・移行ガイドは非対象。

## 非描画の引継ぎ証拠
RC 実測候補 `bbcf34bb6e9b5ff791f092aa722bff2300c5cfe7`（tree `ca264c843967413b07a0a18dda37ed1404770432`）。RC 公開コミットまで Markdown 8件のみの差分。Stable 候補では VERSION とリリース関連 Markdown のみを更新し、実測候補と最終候補の機能・ビルド入力の差分がないことを公開候補の比較で確認する。異なる SHA を再試験したとは扱わない。機能／ビルド入力に差があれば該当証拠を再検証する。
- 公開 API：Apple Swift 6.4.2 / Xcode 27.2、Mac と iOS Simulator の Runtime/Testing は合成除外 75/15、込み 83/16、Beta との差なし。Swift 6.2.3/Linux の同条件比較では除外 74/15、込み 80/16、Beta との差なし。外部利用側契約テスト Mac/iOS 各2件、Linux 外部実行3群・正例2件・負例6ファイル／診断8項目成功。環境間の件数を同一視しない。
- Release 標準テストは Mac/iOS Simulator 各30成功、任意計測4 skip。Document と Sessions の実操作／状態一致、保存・書き出し、取消等は RC 記録参照。iOS と Mac の Document CPU/ライブ保持量比較を各3交互ペアで確認。iOS CPU 中央値差 −1.04433%、ライブ保持量増分 +35,520 B、Mac +0.91859% / +47,824 B（独立レビューで既存予算内）。プロセス単位でありリーク／Machine単体サイズを保証しない。
- 同期遷移 1/10/100/1,000 Machine 各5万サンプルの最大 p95/p99 は Mac 4.334/4.542 µs、iOS Simulator 4.083/4.250 µs（暫定上限 250/1,000 µs 内）。Mac idle Trace OFF 1,000 Machine 472,192 B（5試行 4MiB以内、解放後0）、無入力Task状態0行／陽性対照4行。Linux minimum Swift Release lifecycle 100×10,000成功。長期リーク不在を保証しない。全部の数値は RC 実測候補の証拠。

## macOS Sessions ネイティブ描画（1.0.1 公開前の必須ゲート）
12/25・12/27・12/28 07:52 / 08:02 のメンテナー決定による既存の計測条件を保持する。通常の Mac UI 操作＋ページ単位スクロールは承認済み。元の 520px の数値的同一性を主張しない。12/28 08:52 JST の承認はこの定量比較の期限のみを 1.0.0 から 1.0.1 公開前へ変更する。
- 2026-12-28 の採点外事前確認では、両実装に同じ7方向グループ（下／上／上／下／上／上／下）、各グループ2回のページ操作（計14回／実装）を行った。文字入力、画面遷移、共有 A の編集・明示終了と終了後入力欄非表示、独立 B の編集、最終タイトル A-check-01-02／B-check-01-02 を確認した。純 SwiftUI 20.228 秒、候補19.849 秒で22秒以内。表示アンカーの条件を照合したが、スクロール位置の完全一致や旧520 px操作との同一性を保証しない。独立レビューは操作方法の非採点同等性のみ承認し、実描画の定量判定は未検証。
- 通知センターの重なり検出は解消したが、別ウィンドウの重なり情報が検出され収録前に停止した。これ自体は実画素の遮蔽を証明しない。出荷対象の機能ソースに変更をせず、スクラッチの計測用アプリに初期位置のみを固定する変更を入れ、独立レビューと新規ビルドは成功した。その後、Mac の画面ロックが確認されたため、新規ビルドの実画面動作・ネイティブ同期・実表示帰属を未検証として保持する。Native trace、実フレーム値・ヒッチ値、実測固定リフレッシュ周期 T は未取得（UNMEASURED）。採点結果または合格を主張しない。
- 今後、候補／対照同一バイナリ、実測 SHA/tree、正の対照、固定された実表示先 PID／surface／swap、実測固定リフレッシュ周期 T、視認可能な同一 viewport、操作と時刻の証拠を確認し、6つの新規 PID による3交互ペア（P→C、C→P、P→C）、各 arm 100以上の一意な実表示フレームの結果を記録する。p95/p99 は nearest-rank。正の対照は採点から分離する。以下の既存事前予算は変更しない。

| 対象 | 事前レビュー済み予算（C−P） | 実測候補／純 SwiftUI 対照 | 判定 |
| --- | --- | --- | --- |
| p95 frame time | ペア差中央値 ≤ +T | UNMEASURED | 未判定（1.0.1 前必須） |
| p99 frame time | ペア差中央値 ≤ +T | UNMEASURED | 未判定（1.0.1 前必須） |
| hitch count | 各ペア ≤ +1件 | UNMEASURED | 未判定（1.0.1 前必須） |
| hitch duration | 各ペア総時間 ≤ +T | UNMEASURED | 未判定（1.0.1 前必須） |
| 最大 frame time | 各ペア ≤ +2T | UNMEASURED | 未判定（1.0.1 前必須） |
| 長い hitch（≥3T） | 各ペア件数増加なし | UNMEASURED | 未判定（1.0.1 前必須） |

T は実際の表示に対応する測定済み固定周期であり、公称リフレッシュ周期で代用しない。1.0.1 候補の欠測・予算未達の場合は 1.0.1 公開を保留する。採点後に閾値を変更しない。本試験は固定された代表 Mac シナリオのみに適用し、他端末やすべての描画性能・ヒッチ不在・消費電力を保証しない。

## iOS Simulator 描画
**未計測（UNMEASURED）。** iOS Simulator の Release 標準テスト・操作・CPU/保持量は別証拠。Native 実表示に帰属できる定量結果がないので、フレーム時間／ヒッチ数／時間は不明、Mac の結果で代用しない。物理 iPhone の性能・消費電力も未計測。

## 最終候補、Go/No-Go と公開後確認
最終候補 SHA と実測候補を比較し、VERSION/Markdown 以外の変更なし（ある場合は再検証）。公開候補 revision を空の外部 SwiftPM 利用側から HTTPS で取得し、actual revision/tree と README Counter Release build/test を照合する。本記録のコミット後に実際の候補 SHA と gate 証拠を PR／#68 に記録する。
必須 CI（実際の ARM64 SwiftPM/Xcode/Example と両 reporter、最低 Swift/Linux、Release Governance、Format）、独立レビュー、Codex レビューと未解決所見の確認を exact head で行う。feature/release-1.0.0→develop の通常マージ後、同じ必須 CI を確認する。develop→main も通常の release PR と exact head チェック、独立／Codex レビュー、通常マージ。必須ゲートが欠ければ保留し、閾値変更や強制マージは禁止。
公開ワークフローの成功、注釈付きタグ 1.0.0 の peel・tree、公開 GitHub Release の draft=false／prerelease=false／Latest=1.0.0 を確認する。タグ公開後に README の literal exact 1.0.0 を用いた fresh external consumer Release build/test を行い、実際の結果を #68 に記録する。#46 は 1.0.1 公開前の描画実証・レビュー完了まで開いたままとする。#68 と #35 はこの期限変更以外の必須条件が成立し、実際のタグ／公開済み正式 Release／外部利用確認が完了した後にのみ閉じる。
