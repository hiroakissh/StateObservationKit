# 1.0.0-rc.1 検証記録（公開前草稿・公開後追記）

## 2026-12-28 03:54 JST 追記：RC の公開・導入確認完了

[RC 1.0.0-rc.1](https://github.com/hiroakissh/StateObservationKit/releases/tag/1.0.0-rc.1) は 2026-12-28 03:50:02 JST、非 draft の prerelease（Latest ではない）として公開された。注釈付きタグの peel は main の `4c036a21f5fadc23480d5a986500a5ebf56951ca`、tree は `ef580f77a41eb845d7b6f728e187fb5d3ca79239`。実測対象 `bbcf34bb6e9b5ff791f092aa722bff2300c5cfe7` から最終候補への差分は Markdown 8 ファイルのみであり、異なる SHA を実測したとは扱わない。

[#82](https://github.com/hiroakissh/StateObservationKit/pull/82) 最終 head `a6b38e3ac4bf09461d4ee7b9f846a1a63371c62a` の [CI](https://github.com/hiroakissh/StateObservationKit/actions/runs/52099379066)・[Format](https://github.com/hiroakissh/StateObservationKit/actions/runs/52099379071) と独立／Codex レビュー、develop 統合時の [CI](https://github.com/hiroakissh/StateObservationKit/actions/runs/52118388882)・[Format](https://github.com/hiroakissh/StateObservationKit/actions/runs/52118388847) が成功した。続く [#83](https://github.com/hiroakissh/StateObservationKit/pull/83) head `aad056a427af86ee1ede1953979ee6bdea864c16` の [CI](https://github.com/hiroakissh/StateObservationKit/actions/runs/52137026306)・[Format](https://github.com/hiroakissh/StateObservationKit/actions/runs/52137026307) は実行された ARM64 SwiftPM／Xcode／Example と結果確認を含め成功、独立・Codex レビューも完了、重大な未解決所見なし。develop から通常マージ後の main はレビュー済み head とファイル差分なし。[公開ワークフロー](https://github.com/hiroakissh/StateObservationKit/actions/runs/52155081231) と公開タグ・Release の実照合で公開を確認した。

空の外部 SwiftPM 利用側から HTTPS・キャッシュ無しでタグ版を取得。Xcode 27.2 / Swift 6.4.2、Package.resolved の版・revision と checkout の tree が公開 RC と一致、Release build 8.86 秒、README Counter 1 件成功・0 失敗。[#67 の完了記録](https://github.com/hiroakissh/StateObservationKit/issues/67#issuecomment-8127894566) に証拠を残した。短時間の導入確認であり長期採用・互換性や実機性能の証明ではない。

RC 公開時の macOS・iOS Simulator 描画は共に未計測（UNMEASURED）である。Mac 定量描画を Stable 必須とする期限変更の条件を維持したまま、[#68](https://github.com/hiroakissh/StateObservationKit/issues/68) の最終判定へ進む。以下は公開前当時の記録として保存する。

## 公開前の記録（当時）

**公開判定は保留。** Q4 Production Readiness の [#67](https://github.com/hiroakissh/StateObservationKit/issues/67)。基点は develop `5fa57a99010ca4f36040139549a7f89aad02b654`。公開済み Beta の `f58fc8176dd97f6ce0133f86fad643ce671fcbef` と同じツリー。最終 RC 候補 SHA は未確定。

## 公開互換性の照合

[統合契約](contract.ja.md#09-compatibility)の対象は Runtime の `StateObservationKit` とテスト支援の `StateObservationKitTesting`。`StateObservationKitTimerExample` は同梱サンプル。ソースと文書化した挙動を 1.x の互換性の対象とする。ABI と 0.x 移行は対象外。

| 境界 | Beta の実装と既存証拠 |
| --- | --- |
| 所有者とセッション | `Machine.close()` は後続の受付を閉じる。弱参照の所有者が生存中なら確定済みの状態を読め、所有者解放後の読み取りは `nil`。明示終了の Observation と、弱参照の消失に通知がない点を区別する。既存の独立所有／共有／終了と所有者解放の回帰テストを最終候補でも確認する。 |
| Effect 待機 | `waitForEffects(until:)` の期限切れとキャンセルはドライバの待機を終える。既存テストは取消非協調の Service が期限後も動き、解放後に結果が適用される境界を確認した。 |
| Output | 同期 callback 未設定なら `.outputUnavailable`。設定済み callback の先にある配送・バッファ容量はアプリの入口で扱う。Beta 準備時の外部テストで上限1の入口と、直接送信時の受付の違いを確認した。 |

これらは既存の Beta 前証拠。RC 確定時は両製品を import する外部利用側と正負のコンパイル試験を使い、同期受付・拒否値、Effect の容量・latest・取消と終了、型付き Output と再入、セッション／Binding、Trace の既定 OFF・上限・欠落、テスト支援の待機を確認する。

## 公開 API の比較手順

1. 最終候補と Beta タグをクリーンに取得し SHA を固定する。現行 Apple ツールチェーンで macOS 14 と iOS 17 最低ターゲットの arm64 Simulator 向けに Release ビルドする。実際の Xcode、Swift、SDK 名・バージョン・ビルド、対象 triple を保存する。
2. それぞれのモジュールに同一の `swift-symbolgraph-extract` を使い、`-minimum-access-level public -skip-synthesized-members -omit-extension-block-symbols` を固定する。同じ OS・SDK・コンパイラ・抽出条件で Beta と候補を比較する。両製品のグラフが空でないこと、対象と SDK が一致することを確認する。シンボルの所属、宣言と制約、可用性、準拠および関係を比較し、追加もソースへの影響をレビューする。OS をまたぐ比較では OS 固有の可用性と抽出方式による差を切り分ける。
3. 合成メンバーを含む抽出は、両側とも除外オプションを外して別基準で確認する。利用者が呼び出せる合成メンバーや準拠に影響する変更はレビューする。最低 Swift 6.2（CI の Linux ジョブを含む）と現行 Apple で外部利用側・公開 compile contract を検証する。Apple 専用 API は Apple 側で確認し、別のツールチェーンで採取した一覧を現行 Apple の一覧と直接同一視しない。Apple の Swift 6.2 で取得したスナップショットを比較に使う場合も、同じ Swift 6.2 と同じ SDK で両側を採取する。

先行調査は #80 の `30008c100db968576bc1ffb0231fbab3c27f5fad`。Xcode 27.2／Swift 6.4.2 で、合成メンバー除外の同じ直接抽出により macOS と iOS Simulator の Runtime 75件、Testing 15件が一致した。iOS は公開 API のビルドと抽出まで。この先行調査では合成メンバー込みの一覧を取得しなかった。公開候補で追加取得した証拠は下記に記録する。

## Beta のタグ利用結果

[0.6.0-beta.1](https://github.com/hiroakissh/StateObservationKit/releases/tag/0.6.0-beta.1) は空の SwiftPM 利用側から公開 HTTPS で新規取得できた。バージョン、タグ、`Package.resolved` と実チェックアウトは `f58fc8176dd97f6ce0133f86fad643ce671fcbef` を指した。macOS 27.2.1 arm64／Xcode 27.2／Swift 6.4.2 の `swift test -c release` で README Counter 1件成功。Beta タグの短時間の導入確認で、RC の外部契約試験や画面・性能の証拠は別途必要。検証で使った `.package(url: ..., .exact(...))` は非推奨警告を出した。公開タグに固定する新規例では次の形式を推奨する。

```swift
.package(url: "https://github.com/hiroakissh/StateObservationKit.git", exact: "0.6.0-beta.1")
```

## 候補の証拠と公開前に残る判定

実測の対象は公開候補 `bbcf34bb6e9b5ff791f092aa722bff2300c5cfe7`（tree `ca264c843967413b07a0a18dda37ed1404770432`）。今回の方針反映先の最終 SHA とは区別する。

| 項目 | 確認済みの範囲と残件 |
| --- | --- |
| 公開 API と外部利用側 | 同一ツリーのローカル候補を Xcode 27.2／Swift 6.4.2 で公開 Beta と比較し、macOS と iOS Simulator で公開面に差分なし。合成メンバー除外は Runtime 75／Testing 15 件、込みは 83／16 件。公開 SHA を取得した外部利用側の macOS 契約テスト2件と、同一ツリーの iOS Simulator 契約テスト2件が成功。Swift 6.2.3／Linux x86_64 も公開 RC と Beta の同一条件で比較し、合成メンバー除外 Runtime 74／Testing 15、込み 80／16 件で差分なし。各 revision の外部実行3グループ、正例2件、負例6ファイル／期待診断8項目も成功。Apple と Linux のシンボル数を同一視しない。公開面・最低 Swift 6.2／現行 Apple の証拠を最終 SHA に結び直す。 |
| 標準 Release と同梱シナリオ | macOS と iOS Simulator で各30件成功、任意計測4件スキップ。逆順結果は両環境の合成統合テスト。検証対象候補から新規ビルドした iOS Document の画面で編集・保存・Undo／Redo・書き出し・再読込と保存バイトを確認した。同一候補の macOS Document パリティは XCTest 1件成功。候補35.48秒、純 SwiftUI 対照35.37秒で、保存 A1-B・書き出し A1-BC を両側で確認。同じ機能ソースの macOS Sessions パリティも XCTest 1件成功（43.96秒）。候補・対照の表示領域は同じ 520×262／リスト 520×230 で、各7回の同じスクロール、共有 A の最終タイトル A-check-01-02、明示終了後の入力非表示、独立 B の最終タイトル B-check-01-02 を確認した。これらのパリティは描画定量測定ではない。 |
| CPU とライブ保持量 | iOS Simulator の同一 Document 操作で CPU・live malloc 各3交互ペア、5秒待機／75秒操作／10秒静置、計12新規 PID を実測し、XCTest パリティ1件と計測2件成功。物理 Mac の画面はロックしたまま、仮想画面の操作と保存 A1-B・書き出し A1-BC を照合した。候補／対照の CPU 中央値は 15.131334／15.291023 秒（−1.04433%）、live malloc 増分中央値は 10,408,080／10,372,560 B（＋35,520 B）。同一候補の macOS arm64 Release（macOS 27.2.1、Xcode 27.2）で監視付きの Document 比較を実施。各3交互ペア、5秒待機／75秒操作／10秒静置、計12新規 PID、XCTest 2件成功。純 SwiftUI 対照に対する中央値差はアプリプロセス CPU +0.91859%（予算 +10%）、live malloc 増分 +47,824 B（予算 +512 KiB）。macOS CPU 中央値は候補／対照 10.433295／10.338328 秒、live malloc 増分中央値は 2,398,480／2,350,656 B。両環境の中央値差は事前の Document 予算内であると独立レビューで確認した。Document の計測窓に限ったプロセス単位の結果であり、リークや Machine 単体のサイズを保証しない。 |
| 同期遷移・アイドル | 同期遷移は両環境で1／10／100／1,000 Machine、各5万サンプルを取得。最大 p95／p99 は Mac 4.334／4.542 µs、iOS Simulator 4.083／4.250 µs で暫定上限 250／1,000 µs 以内。Mac の無入力・Trace OFF では1,000 Machine の live malloc 増分472,192 B（5試行、解放後差分0、4 MiB予算内）と、陽性対照4状態行／無入力0状態行を確認した。Trace 計測は短時間のプローブであり、常時のリーク不在を保証しない。最低 Swift 6.2.3/Linux の Release では opt-in ライフサイクル試験100×10,000入力（合計100万入力、終了と弱参照解放の確認）が成功。過去の Alpha/Beta 測定値は別の候補の証拠。 |
| macOS 描画 | 低容量のネイティブ計測で、正の対照の遅延を対象 PID・サーフェス・表示 swap に結び付けられた。Sessions の候補と純 SwiftUI 対照のフレーム時間・ヒッチは **未計測（UNMEASURED）**。採点前の接続診断は `com.apple.dt.AutomationModeUI`（layer 1000、alpha 1）のウィンドウ領域が対象と重なるメタデータを検出したため、保守的な可視性ガードが停止した。この情報自体は不透明な画素による実遮蔽を証明しない。収録・実表示への帰属と予算判定は未成立。2026-12-27 20:02 JST のメンテナー承認により、同じ代表操作・手法・固定実測周期・事前レビュー済み予算で行う macOS の定量比較だけを Stable 公開前に移す。 |
| iOS Simulator 描画 | **フレーム時間・ヒッチは未計測（UNMEASURED）**。Hitches が非対応。Hitches を外した収録も、対象アプリの停止を signpost で確認できた一方、実表示に帰属できる表に行がなかった。描画の数値・予算判定は行わない。 |

環境別条件は [統合契約 §10](contract.ja.md#10-stable-と判定記録) の 2026-12-27 20:02 JST の決定に従う。RC では両環境の描画を未計測と開示し、macOS の描画定量評価だけを Stable の公開前に移す。[#46](https://github.com/hiroakissh/StateObservationKit/issues/46) は未完了のままとし、macOS の必須定量結果・予算判定を [#68](https://github.com/hiroakissh/StateObservationKit/issues/68) から参照できるようにする。iOS の描画未計測を Mac の値で代替しない。ヒッチ0件、描画予算合格、実機性能・電力の保証は主張しない。

### 残る RC 判定

- 上記は独立レビュー済みの非描画証拠。最終候補 SHA と実測候補の機能ソース・ビルド入力を照合し、変更のない範囲の証拠を引き継ぐ。異なる SHA で再試験したとは扱わない。公開 API・契約・導入手順・最低／現行ツールチェーンも最終候補へ結び直し、公開 Git の外部導入を確認する。
- [#67](https://github.com/hiroakissh/StateObservationKit/issues/67) の必須 CI（実際の ARM64 SwiftPM／Xcode／Example と結果検証、最低 Swift、Release Governance、Format）、独立レビュー、Go/No-Go は最終候補で保留。Issue と文書の期限変更も整合させる。必須条件が欠ける、または重大所見が残る場合は RC も公開しない。
- Go の後に既存のリリース手順で注釈付きタグ、公開済みプレリリース（Latest ではない）、対象タグの外部利用を確認する。公開後の利用結果・重大所見の処置も #67 に記録する。Stable は #68 と #35 の全必須条件を満たすまで保留する。
