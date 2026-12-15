# 0.3.2 候補の検証メモ

> この文書は 0.x の設計・実装記録です。Alpha の公開 API と利用方法は [現行ガイド](usage.md) を参照してください。

対象は Q1-M1-2、Q1-M3-1/2、Q1-M4-3 と Q4 の運用品質。基準は main の 488e7b4。

## 状態確定の境界

以前は Effect が中断すると、別の dispatch が同じ idle から stopped を確定できた。先行処理が再開すると running、done と上書きした。DispatchConcurrencyTests では AsyncStream で Effect の開始と再開を分け、待機数または履歴で割り込み到達を確認する。旧実装では待機数を 0 として、割り込みとキャンセルの2テストで計5個のアサーションが失敗した。

- Transition は Actor 受付順の FIFO。Task の作成順は保証しない。Effect 前の照合から follow-up 終了まで実行権を渡さず、外部副作用を伴う再試行を避ける。確定は遷移ごとであり、読取側は途中の確定状態を参照できる。
- 待機キャンセルと実行権移譲は Actor 上で同じ継続を取り除くため、再開は一度だけ。移譲直後のキャンセルでも defer で次へ渡す。キャンセルは協調的で、最終チェック後の確定や外部副作用を取り消さない。
- Observation は MainActor の受付順で直前の Task を待ち、実行時の状態で可否を再判定する。中継 Task を省き、最後の公開時に末尾参照を外す。呼び出し元のキャンセルで受付済みの操作を破棄しない。dispatch は Machine を弱参照する。Reducer が Machine を強く捕捉した場合は別途循環参照に注意する。
- 同一 Machine の Effect から dispatch、Reducer から send を await すると相互待ちになる。Effect では次の Action を返す。終了しない処理や無限の follow-up は後続を止める。キューは上限なしで、Transition の配列先頭削除は待機数に比例する。

## Observation と互換性

[Apple Observation](https://developer.apple.com/documentation/observation) と Swift 6.4.3 の公開インターフェースを照合した。iOS 17 / macOS 14 の @Observable と @ObservationIgnored を維持し、canSend が読む保留数は追跡し、内部 Task は追跡しない。OS 26 の Observations は非同期の値の列、OS 27 の ObservationTracking と withContinuousObservation は継続的な観察を提供する。これらは Action の受付や確定順を管理しない。最低 OS で使えないため必須化せず、履歴には既存の TransitionRecorder を使う。

## 関連変更と Issue（2026-12-14 時点）

- #28（61fdf68）はリリースブランチ、VERSION、タグと検証の自動化。候補とは自動マージ可能な差分だが、CI の起動条件が変わる。VERSION は 0.3.1。今回は取り込まない。
- #29（e947840）はフォーム、Timer、Observation の追跡とログを追加する Draft。#28 との間にテキスト競合なし。候補とは Package.swift、ObservationDrivenStateMachine.swift、ObservationDrivenStateMachineTests.swift が競合する。統合時は単一 Task での公開と trace 通知の順を再検証する。Swift 6 検証用コピーには Examples が存在する場合のみ含める。
- #6 は未完了の親 Issue。#7、#9 は用語と文書優先順位、#10、#11 は Player の依存注入と ScreenModel、#12 は日英 README と usage、#15 は protocol と mock の実装・説明がある。日英 README の明示的遷移、記録、Observation の各例と usage の第1〜3節を Swift 6 でコンパイルした。usage では Task 型名の衝突と MainActor からのクロージャ送信を修正した。これらの Issue は open で、全コード例の独立ビルドや受入条件の全件確認は未実施。
- #8、#13、#14 は本変更で契約と sleep を使わない実機テストを補強。#18 は validate.sh と追加の Swift 6 検証で対応。いずれも open。#16、#17 は closed。Issue 状態は変更しない。

## 再検証

- ./scripts/validate.sh で既定モードの全テストと complete チェック。./scripts/test_swift6.sh で検証用コピーの tools version を 6.0 にし、Swift 6 モードでテストする。公開マニフェストは 5.9 のまま。全体への -swift-version 強制は Linux で XCTest 生成コードまで変更するため避ける。
- ./scripts/format.sh check で全件を確認する。#29 の変更ファイルでも末尾カンマ、改行、インデント違反を再現した。#29 固有ファイルは本候補の変更対象外。
- Apple SDK 固有のテストは PR の GitHub Actions で確認する。Example Build は独立サンプルがない場合にスキップされる。SwiftUI サンプル自体はライブラリに含まれる。最低 OS の実機動作は別途確認が必要。
