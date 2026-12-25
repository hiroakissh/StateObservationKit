# 1.0.0-rc.1 検証記録（草稿）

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

先行調査は #80 の `30008c100db968576bc1ffb0231fbab3c27f5fad`。Xcode 27.2／Swift 6.4.2 で、合成メンバー除外の同じ直接抽出により macOS と iOS Simulator の Runtime 75件、Testing 15件が一致した。iOS は公開 API のビルドと抽出まで。合成メンバー込みの基準、最終 RC SHA の基準、最低 Swift 6.2 の候補側検証は未確定。

## Beta のタグ利用結果

[0.6.0-beta.1](https://github.com/hiroakissh/StateObservationKit/releases/tag/0.6.0-beta.1) は空の SwiftPM 利用側から公開 HTTPS で新規取得できた。バージョン、タグ、`Package.resolved` と実チェックアウトは `f58fc8176dd97f6ce0133f86fad643ce671fcbef` を指した。macOS 27.2.1 arm64／Xcode 27.2／Swift 6.4.2 の `swift test -c release` で README Counter 1件成功。Beta タグの短時間の導入確認で、RC の外部契約試験や画面・性能の証拠は別途必要。検証で使った `.package(url: ..., .exact(...))` は非推奨警告を出した。公開タグに固定する新規例では次の形式を推奨する。

```swift
.package(url: "https://github.com/hiroakissh/StateObservationKit.git", exact: "0.6.0-beta.1")
```

## 公開前に残る判定

- [#46](https://github.com/hiroakissh/StateObservationKit/issues/46) の macOS と iOS Simulator Release における、候補と純 SwiftUI 対照の同一操作のフレーム時間・ヒッチ比較。macOS は計測法の較正まで。iOS Simulator では試した Instruments の Hitches が非対応。両環境とも候補の数値は未取得。代表操作、収録方法、性能予算を事前にレビューし、測定結果を記録する。
- 最終候補 SHA の公開面・文書・README の導入手順、外部利用側、最低／現行ツールチェーン、macOS と iOS Simulator Release（標準テストと同梱画面）、製品非依存の代表シナリオ、必須 CI と独立レビューを照合し、Go/No-Go を記録する。
- Go の後に `feature/release-1.0.0-rc.1` → `develop` → `main` の既存フローで進め、注釈付きタグ、公開済みプレリリース、公開タグの外部利用を確認する。手順は [リリース運用](../release_workflow.ja.md) を参照。
