# AGENTS

このリポジトリを扱う自動化エージェント向けの手順です。

- 指示と同じ言語で返答すること。
- `make_pr` を呼び出す前に必ず `git commit` を完了させること。

## 参照優先順位

新しい作業では、既存実装よりも次の文書を優先して判断すること。

1. 1.0 の作業は [統合契約](docs/v1/contract.ja.md) と [親Issue #35](https://github.com/hiroakissh/StateObservationKit/issues/35) を優先する。
2. 現行公開 API は `docs/architecture.ja.md`、`README.ja.md` と実装を照合する。`Action` / `ActionType` は現行公開 API の用語。
3. 日英 ROADMAP の Q1〜Q4 は 0.x の履歴・背景として参照する。

## プロジェクト専用 Skills

- このプロジェクト固有の Skill は `.codex/skills/` 配下を正本とすること。
- ロードマップ準拠の planning / review / implementation を行うときは `.codex/skills/state-observation-roadmap/SKILL.md` を参照すること。
- グローバルな `$CODEX_HOME/skills` に同名 Skill が存在しても、このリポジトリ内の定義を優先すること。

## 基本ワークフロー

1. Foundation、Alpha、Beta、RC、Stable の対象段階と親計画の子Issueを紐付ける。
2. 依存Issueの状態、現行APIと目標契約の違い、必要な検証証拠を確認する。
3. 対応する設計文書を確認し、変更対象を API / docs / sample / tests のどれかに分解する。
4. 実装差分だけでなく、必要なドキュメントとサンプルコードの追従も同一変更で扱う。
5. 変更後は `./scripts/validate.sh` を標準検証入口として使うこと。
6. docs-only change でローカルの Swift 検証を省略する場合は `./scripts/validate.sh docs-only` を使い、skip reason を PR や作業報告に明記すること。

## アーキテクチャルール

- 静的依存は View → Application、Application → Domain / Service Protocol、Infrastructure → Service Protocol とする。Service の具象実装を組み立てるのは composition root。
- StateMachine から具体的な Infrastructure 実装を直接参照しないこと。依存は Protocol または Environment 経由で注入すること。
- 状態変更は Machine の公開 API (`dispatch(_:)` や将来の送信 API) を通してのみ行い、外部から直接 `state` を書き換えないこと。
- 遷移・状態・入力は明示的に列挙し、`default` ケースで網羅性を逃がさないこと。
- サンプルコードは「動く例」よりも「推奨アーキテクチャの例」を優先すること。
- Observation 対応は `canImport(Observation)`、SwiftUI サンプルは `canImport(SwiftUI) && canImport(Observation)` を守ること。
- Observation 系の reducer 実行順序は決定的でなければならない。順序保証を壊す並行更新を持ち込まないこと。

## フェーズ別の実装方針

- Foundation は契約と現行版の安全・リリース監査を扱う。
- Alpha は型、Runtime、Testing、Effect、SwiftUI、静的検査、Trace と ÉCHO Preview の基準を順に揃える。
- Beta、RC、Stable は前段の測定と振り返りからスコープを決め、親Issueの必須ゲートを個別に判定する。

## テストルール

- 遷移の正常系だけでなく、無効遷移、effect failure、順序保証、follow-up action、mock 差し替えも検証すること。
- 1.0 は本番 Runtime の TestMachine と注入 Service を優先する。0.4.x のサンプルでは `ObservationDrivenStateMachineMock` を使い、副作用を隔離できる。
- `sleep` に依存するテストは暫定措置として扱い、より決定的な完了通知や await 可能 API に置き換えられないか検討すること。
- 標準 validation は `./scripts/validate.sh` とし、その中で `swift test` と `swift build -Xswiftc -strict-concurrency=complete` を実行すること。
- docs-only change でコンパイルを省略した場合でも、skip は例外扱いとして明示すること。

## レビュー観点

- 変更はどの段階と子Issueに対応しているか。自己レビュー、独立レビュー、実機・CIの証拠を区別したか。
- 用語の一貫性が保たれているか。
- docs / sample / tests / public API が同じ設計方針を示しているか。
- サンプルやテストがアーキテクチャ違反を教える形になっていないか。

## リリース

- タグ作成やリリース作業は、ユーザーが明示的に求めた場合のみ行うこと。
