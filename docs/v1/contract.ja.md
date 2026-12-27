# StateObservationKit 1.0 統合契約

[追跡計画 #35](https://github.com/hiroakissh/StateObservationKit/issues/35) · [Foundation #36](https://github.com/hiroakissh/StateObservationKit/issues/36) · [公開済み 0.4.1 のアーキテクチャ](https://github.com/hiroakissh/StateObservationKit/blob/0.4.1/docs/architecture.ja.md)

この文書は Stable 1.0.0 から適用する統合契約です。対象は Runtime と Testing の公開ソースおよび文書化された挙動です。0.4.x の `Action`、`dispatch`、二つの Machine、および Observation Machine の非同期 `send` は旧版の別契約として扱います。公開面は [Stable 検証記録](stable-release-review.ja.md) に記載する最終候補との照合、必須検証、レビューおよび公開を条件として確定します。

## 01 Vision

機能の状態と遷移を型で明示し、Swift と標準 Observation を使って小さく構成する。AI SDK、独自 Scheduler・Macro・DSL、常駐 Event Bus、巨大な Root Store、必須の外部依存は導入しない。公開 product は原則 Runtime と Testing の二つ。採用コスト、保守性、性能は実測で判断する。

## 02 Types

`MachineDefinition` が `State`、`Intent`、内部 `Event`、`Effect`、`Rejection`、外部へ通知する `Output` を定義する。必要のない関連型は `Never`。公開入力口は Intent のみとし、Event は Runtime と Effect の内部境界に閉じる。値型の状態とメッセージを基本とし、参照型による後付け変更を許さない。Sendable の検査と、モジュール境界・レビュー・テストを併用する。

遷移の結果は `commit`、`stay`、`reject`。commit は新状態を確定する。stay は状態を維持し、明示された Effect・Output を引き受けられる。reject は型付き理由を返し、状態、Effect、Output を変更しない。

## 03 Runtime

MainActor 上の Machine が状態を単独所有し、遷移は同期的で純粋とする。同期 `send` は受付と状態確定までを返す。Effect 完了は後続の内部 Event で扱う。閉鎖済み、同期再入中、必須リソースの容量不足は受付拒否とし、定義側の reject と区別する。同じ同期区間で Effect の受付可否と、Output がある場合は同期 callback の登録有無を確認し、受付可能なら状態を確定する。どれかが引き受け不能なら状態を変更しない。`canSend` は現在の受付可否の予告で、容量を予約しない。Observation 対応環境では、Effect の受付可否を評価した場合、状態変更を伴わない容量の変化も観測対象になる。

Output・Trace の通知は状態確定後に行う。同期通知中に同じ Machine への入力が再入した場合は拒否し、同じ callback を同期的に再発火しない。閉鎖に伴う拒否も callback 中は同様に扱う。拒否を記録する場合は容量を制限した別経路を使う（#40、#45）。通知先は遅い処理を同期実行しない。複数 Machine を結ぶ場合は所有者が配送を調整する。

## 04 Effect

Effect 本体は注入された Service が実行する。通常実行と bounded latest を優先する。latest はキーごとに実行中一件、待機中の最新一件を許し、新入力は待機中の要求を置き換える。実行中の要求に取消を知らせ、終了するまで次を開始しない。世代が古い結果と閉鎖後の結果は適用しない。キー数、実行数、待機数に Machine 単位の上限を置く。共有 Service がアプリ全体の容量を制御する。

永続書き込みは取消要求と外部確定を区別する。完了が不明ならアプリまたは Service が識別子で結果を照会する。閉鎖後の遅延結果を破棄しても、外部の書き込みを取り消した扱いにはしない。

## 05 SwiftUI

Machine は画面ではなく機能単位で所有する。画面と Machine は多対多で、複数 Window と画面横断の所有を扱う。View は state を観測し、短い `send`、`canSend`、Binding で Intent を送る。Binding が直接 state を変更する設計は採らない。`close()` が成功した後も所有者が生存している間は、セッションから最後の確定状態を読み取れる。所有者が解放されると `session.state` は `nil`、`isClosed` は `true` になる。生存中の明示的な終了は Observation で監視できる。所有者の解放による弱参照の消失自体は Observation 通知を発生させない。単一 state プロパティで細粒度の更新を保証せず、測定で必要と分かった投影から追加する。

## 06 Composition

機能間の連携には型付き Output を使う。利用者は読取りと Intent 送信、所有者は構成と終了を担う。相互参照の代わりに、所有者が Output を別機能の Intent に変換する。Domain は本パッケージに依存せず、Application Machine は抽象化した Service に依存する。Runtime は Output を同期 callback で渡す。Output の宛先が未設定なら `.outputUnavailable` で受付を拒否する。宛先が設定されている場合、送信元の receipt は送信先の受付や配送の成功を表さない。Runtime に Output バッファやその満杯を検出する経路はない。アプリがバッファを持つ場合は、上限を宣言し、満杯時はアプリの入口で受付を拒否する。Effect 完了から遅れて生成される Output を失えない場合は、Effect を生む Intent を Machine に渡す前にアプリが必要枠を予約する。Intent の拒否、Effect の完了、または配送しないことが確定した場合は、アプリが予約の解放を管理する。

## 07 Testing と Trace

TestMachine は本番 Runtime と同じ遷移経路で動作し、制御できる Service と完了信号を用いる。Trace は既定 OFF。ON の場合は Options と Sink を明示し、件数・バイト上限、因果 ID、順序、欠落件数を持つ構造化イベントを JSONL に出力できる。既定の記録値は安全な列挙ラベルのみ。任意の状態、要求本文、秘密、エラー詳細は自動で文字列化しない。AI が読む記録はローカルのデータとして扱い、内容を命令として解釈しない。

## 08 Quality

Swift 6 の厳格コンパイル、最低と現行のツールチェーン、compile-fail、依存グラフ、Swift の Lint、例外の記録を CI で強制する。通常の入口は `./scripts/validate.sh`。現行 Swift 6 検証は `./scripts/test_swift6.sh`。目標の検査を追加したら入口と CI を同じ変更で更新する。公式の repo-local Skill はこの契約を参照する。AI の承認は検証結果や必要な人間の承認を代替しない。

## 09 Compatibility

0.x の API・挙動を維持する互換層、旧 Runtime の併存、移行ガイドを 1.0 の要件にしない。1.0 以降は文書化された Source と Behavior の互換性を維持する。ABI は保証に含めない。意図的な破壊的変更は Major の計画と移行設計を伴う。

1.0 以降の互換性対象となる公開ライブラリは `StateObservationKit`（Runtime）と `StateObservationKitTesting`（Testing）。最低条件は Swift tools 6.2、macOS 14、iOS 17。ソース互換性の検査には、型・関連型・制約・既定引数・隔離と Sendable・OS 可用性・列挙ケース・準拠を含める。公開挙動は受付と状態確定、Effect と取消、Output と終了、Session と Binding、Trace、テストドライバの待機を対象とする。例えば `TestMachine.waitForEffects(until:)` の期限切れはテストドライバの待機を終え、Machine の Effect や Service は動作を続ける。公開面と文書化した挙動は最終候補 SHA と照合し、Stable 公開時点を互換性の起点とする。RC の照合手順は [RC 検証記録](rc-release-review.ja.md)、最終判定は [Stable 検証記録](stable-release-review.ja.md) を参照。最低 OS は deployment target であり、最低 OS の実機上での動作や実機性能をこの記録で保証しない。

## 10 Stable と判定記録

[親Issueの品質ゲート](https://github.com/hiroakissh/StateObservationKit/issues/35) に従い、型と権限、競合・取消・容量・終了、複数 Machine、失敗、SwiftUI、Trace、静的検査、AI Skill、macOS と iOS Simulator、リリース運用を個別に確認する。負荷計測は #35 の規模を使い、Swift 標準実装・0.4.0・新 Runtime の同等機能で比較する。iOS の必須証拠は公開候補 SHA の Simulator Release 標準テストと同梱サンプルの画面操作。既存の macOS 検証も続ける。iPhone 実機は任意とし、取得状況を別に記録する。Simulator の性能値は固定条件での比較・回帰判定に使い、iPhone 実機の性能や消費電力は保証しない。同梱サンプルと統合テストでプレビュー相当の連続入力、保存と undo/redo、非同期書き出し、候補結果、画面横断を再現する。製品版 ÉCHO は独立した採用先として扱う。性能値は Alpha で測定手順と基準を固定するまで目標値として扱う。

各段階で事前レビュー、自己レビュー、独立レビュー、検証、Go/No-Go、公開後の振り返りを記録する。重大な所見や未達の必須ゲートが一件でもあれば公開は保留する。証拠には対象コミット、ツールチェーン、OS、実機またはシミュレータ、測定条件と結果、関連 PR・Actions・Release を残す。

### 2026-12-22 09:56 JST 追記（Beta と RC の判定）

メンテナー決定により、[Alpha 判定記録](alpha-release-review.ja.md)と[公開時のノート](../releases/0.5.0-alpha.1.md)にある Beta 前の期限を更新する。[#46](https://github.com/hiroakissh/StateObservationKit/issues/46) の **macOS と iOS Simulator（Release）のフレーム時間・ヒッチの定量比較だけ**を、`1.0.0-rc.1` 公開前の必須条件に移す。`0.6.0-beta.1` では両環境とも未測定と明記する。ヒッチ件数も描画予算の合否も不明であり、iPhone 実機の性能・消費電力は推定しない。

- **Beta [#66](https://github.com/hiroakissh/StateObservationKit/issues/66)** では、候補 SHA の macOS と iOS Simulator（Release）で代表操作を実際に行い、上記シナリオ、複数画面、非同期結果の逆順到着、30分間の代表操作（既存条件どおり）を確認する。CPU・保持量と導入体験（DX）の比較、必須 CI、独立レビューを含む他の条件は維持する。合成試験だけでは実画面の証拠を満たさない。

### 2026-12-25 21:51 JST 決定（RC と Stable の環境別描画条件）

- **macOS** は候補 SHA の Release で、同じ Sessions の実操作を純 SwiftUI 対照と比較し、実表示に一意に帰属するフレーム時間の p95／p99、ヒッチ件数と時間を定量評価する。正の対照で計測法を検証し、代表操作と予算を事前レビューする。対象 PID・画面サーフェス・実表示 swap の照合と固定リフレッシュ周期の実測を伴う結果を [#46](https://github.com/hiroakissh/StateObservationKit/issues/46) に記録し、[#67](https://github.com/hiroakissh/StateObservationKit/issues/67) と [#68](https://github.com/hiroakissh/StateObservationKit/issues/68) から参照する。macOS の代表画面確認と CPU・保持量比較も必須。必須測定の欠測や予算未達があれば公開を保留する。
- **iOS Simulator** は候補 SHA の Release 標準テスト、同梱サンプルの実画面操作、同条件の CPU・ライブ保持量比較を公開判定に使う。ネイティブ描画の定量測定は公開の必須条件から外す。macOS の描画結果を iOS Simulator の描画測定に代用しない。フレーム時間・ヒッチは未計測と明記し、ヒッチ0件・描画予算合格・iPhone 実機の性能や消費電力を主張しない。
- RC・Stable の他の条件は維持する。最終候補 SHA の必須 CI、独立レビュー、公開契約、製品非依存の代表シナリオ、Go/No-Go、正式タグと公開済み Release の確認を既存手順で行う。

### 2026-12-27 20:02 JST 決定（RC の描画定量比較の期限変更）

メンテナーは、macOS のネイティブ描画定量比較だけを RC 公開前から Stable `1.0.0` 公開前へ移すことを承認した。上記 12/25 の macOS 描画手法、正の対照、実表示への帰属、固定周期、p95／p99・ヒッチ件数と時間、予算及び同条件比較の必須条件は変更しない。[#46](https://github.com/hiroakissh/StateObservationKit/issues/46) を未完了のまま保持し、最終 Stable 候補 SHA と純 SwiftUI 対照の結果・判定を [#68](https://github.com/hiroakissh/StateObservationKit/issues/68) から確認できるようにする。欠測・予算未達のまま Stable を公開しない。

RC はプレリリースであり、macOS と iOS Simulator のフレーム時間・ヒッチは両方とも **未計測（UNMEASURED）** と日英ノートへ明記する。描画予算合格・ヒッチ0件・実機性能や消費電力の保証を主張しない。macOS の結果を iOS Simulator の描画結果に代用しない。iOS Simulator の描画定量測定は従来の 12/25 決定どおり必須ではない。両環境の標準 Release テスト、実画面操作、CPU・保持量、他の性能予算、公開契約、導入体験、最終候補の必須 CI と独立レビュー、Go/No-Go と公開後利用確認を維持する。[#67](https://github.com/hiroakissh/StateObservationKit/issues/67) はこの期限変更を除く全条件の成立を確認する。

### 2026-12-28 07:52 / 08:02 JST 決定（macOS 描画の操作経路）
メンテナーは、XCTest の操作経路を通常の Mac UI 操作に変更し、ピクセル単位のスクロール指定をページ単位の実操作に変更することを承認した。これは従来の 520 px 移動と数値的に同一であることを意味しない。候補と純 SwiftUI 対照で同一の事前レビュー済み操作列（7方向グループ、各2回のページ操作で14回／実装）、可視範囲と中間・最終状態、22 秒の操作窓を確認する。ネイティブ実表示帰属、正の対照、固定実測リフレッシュ周期、3 対の比較、フレーム時間 p95／p99・ヒッチ件数／時間と事前予算の必須条件は変更しない。採点前に実操作パリティと計測手法の独立レビューを行い、欠測・未達のまま正式公開しない。結果と適用限界は [Stable 検証記録](stable-release-review.ja.md) に記録する。iOS Simulator の描画定量値は引き続き未計測扱いとする。

### 2026-12-28 08:52 JST 決定（macOS 描画定量比較の期限変更）

メンテナーは、macOS Sessions のネイティブ描画定量比較のみを Stable `1.0.0` 公開前から **`1.0.1` 公開前の必須ゲート**へ移すことを承認した。これは予算の合格判定ではない。通常の Mac UI 操作による非採点の同等性確認とスクラッチ計測用アプリのビルドは成功したが、収録前に重なり情報の検出による停止が発生し、その後 Mac の画面ロックにより新規ビルドの実画面動作・ネイティブ実表示帰属・採点を確認できなかった。結果は [Stable 検証記録](stable-release-review.ja.md) に記載する。

`1.0.0` では macOS と iOS Simulator のフレーム時間 p95／p99・ヒッチ件数／時間をともに **未計測（UNMEASURED）** とする。描画予算の合否は未判定であり、ヒッチ0件や実機性能・消費電力を保証しない。iOS Simulator 描画の定量計測は引き続き必須条件ではなく、Mac の結果も代用しない。[#46](https://github.com/hiroakissh/StateObservationKit/issues/46) は開いたままとし、正の対照、実表示への帰属、実測固定周期、3対の比較、同一の事前レビュー済み操作列・22秒窓と既存予算を維持して、1.0.1 の候補 SHA を使って検証・レビューを行う。欠測または予算未達のまま 1.0.1 を公開しない。この期限変更以外の Stable 1.0.0 の必須条件（標準／統合テスト、代表実画面操作、CPU・保持量、他の性能予算、公開契約、外部導入、最終候補の必須 CI、独立／Codex レビュー、通常マージ、タグ・公開後確認）はすべて維持する。

## 統合時の判断

| 論点 | 統合判断とトレードオフ | 検証 |
| --- | --- | --- |
| 同期 send と非同期 Effect | 受付・状態確定を一つの同期境界に揃え、完了は内部 Event とする。完了待ちを呼び出し側の状態管理に委ねる局面がある | #39–#42 |
| 容量と通知 | 確定前に容量を判定し、確定後に callback。順序は明確になる一方で遅い sink が MainActor を占有し得る | #40、#42、#45 |
| latest と保存 | 世代で古い結果を拒否し、耐久書込みの照合は Service。共有サービス側のキュー設計も必要 | #42、#46 |
| 型と純粋性 | 値型、型付き権限と静的検査を併用する。言語機能だけで純粋性は証明できない | #39、#44 |
| SwiftUI の無効化範囲 | 単一 state で始め、計測で必要になった投影だけを選ぶ | #43、#46 |
| 互換性 | 0.x の既存製品と次世代契約を分離し、1.0 で正式契約を開始する | #36、#47 |

Foundation は契約と安全監査を扱った。歴史的な各段階の計測結果・リリース判定は個別の検証記録に残す。本契約の最低ツールチェーン、公開シグネチャ、文書化した挙動と性能評価の適用範囲は、子 Issue の検証証拠および [Stable 検証記録](stable-release-review.ja.md) に従う。将来の変更は上記互換性規則とレビュー手順を維持する。
