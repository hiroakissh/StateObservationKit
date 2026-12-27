# Release Workflow

StateObservationKit の release governance は、`develop` を統合ブランチ、`main` を release ブランチとして分離し、`VERSION` を release tag の single source of truth として扱います。branch strategy もこの前提に揃えます。

## Branch Strategy

| Branch / Prefix | Role | Rules |
| --- | --- | --- |
| `develop` | default branch / integration branch | 日常開発の基準線です。PR の受け口を基本的にここへ集約します。 |
| `feature/release-x.y.z` | stable release train branch | `develop` から切る stable release train 本体です。`VERSION=x.y.z` に更新します。 |
| `feature/release-x.y.z-beta.n` | prerelease train branch | beta などの prerelease を扱う release train です。`VERSION=x.y.z-beta.n` に更新します。 |
| `feature/<topic>` / `fix/<topic>` / `docs/<topic>` | work branch | release train branch から派生してよい通常作業ブランチです。release train と区別するため、`feature/release-...` は使いません。 |
| `main` | release branch | `develop` からの PR merge のみ受け付け、workflow でも merged PR 由来の push だけを release 対象にします。 |

## Branch Roles

| Branch | Role | Rules |
| --- | --- | --- |
| `develop` | default branch / integration branch | 日常開発の基準線。`ci.yml` と `format.yml` はこのブランチへの push / PR を基準に実行し、最終確認の場所として扱います。 |
| `feature/release-x.y.z` / `feature/release-x.y.z-beta.n` | release train branch | `develop` から作成し、branch suffix と `VERSION` を一致させます。通常作業ブランチから戻す PR と `develop` へ統合する PR で `ci.yml` / `format.yml` が動きます。release train への push では `release-train-push.yml` による軽量な version 整合チェックと `format.yml` を実行し、全 CI は統合 PR と `develop` への push で行います。 |
| `main` | release branch | `develop` からの PR merge のみ受け付け、merge 後に `release-tag.yml` が merged PR 由来の commit だけを release tag 化します。 |

既存の tag が `0.3.1` のように `v` なしなので、今後も同じ形式を維持します。

## VERSION Rules

- release version は repo 直下の `VERSION` ファイルで管理します。
- `VERSION` は `MAJOR.MINOR.PATCH` または `MAJOR.MINOR.PATCH-prerelease` 形式を使います。
- `feature/release-x.y.z` と `feature/release-x.y.z-beta.n` では、branch suffix と `VERSION` を一致させます。
- `main` merge 時に `VERSION` が前回の `main` と異なる場合、または `VERSION` 導入直後で同名 tag がまだ存在しない場合だけ、新しい annotated tag を作成します。
- beta のような prerelease も `VERSION` にそのまま表現します。例: `1.4.0-beta.1`

## Recommended Flow

1. `develop` から stable なら `feature/release-x.y.z`、beta なら `feature/release-x.y.z-beta.n` を作成します。
2. release train branch 上で `VERSION` を対象 version に更新します。
3. 必要な追加機能や修正は release train branch から `feature/<topic>` や `fix/<topic>` を切り、最終的に release train branch へ戻します。
4. release train branch を `develop` に merge し、`develop` 上の CI / format / review で最終確認します。
5. `develop` の CI が通ったら、`Release x.y.z` というタイトルで `develop -> main` の PR を作成します。個別の PR は変更内容が分かるタイトルにし、対象 PR と互換性に関する情報をリリース PR にまとめます。
6. `main` へのマージ後、`release-tag.yml` が注釈付きタグを作成し、自動生成したリリースノートとともに GitHub Release を公開します。プレリリースには GitHub のプレリリース設定を適用します。

## Beta / Pre-release Outlook

**2026-12-22 09:56 JST** — [統合契約 §10](v1/contract.ja.md#10-stable-と判定記録) に従い、macOS と iOS Simulator（Release）のフレーム時間・ヒッチの定量比較だけを [#66](https://github.com/hiroakissh/StateObservationKit/issues/66) から [#67](https://github.com/hiroakissh/StateObservationKit/issues/67) へ移す。`0.6.0-beta.1` の日英ノートには両環境とも未測定、ヒッチ件数は不明と記し、iPhone 実機の性能・消費電力は推定しない。その他の Beta 条件は維持する。`1.0.0-rc.1` の公開前に [#46](https://github.com/hiroakissh/StateObservationKit/issues/46) で両環境の比較結果を確認する方針だった。

**2026-12-25 21:51 JST 更新** — RC と Stable の描画定量比較は macOS の必須条件とする。iOS Simulator Release は候補 SHA の標準テスト、同梱画面、CPU・ライブ保持量比較で確認し、フレーム時間・ヒッチは未計測と記載する。詳細と他の必須条件は [統合契約 §10](v1/contract.ja.md#10-stable-と判定記録) を参照。

**2026-12-27 20:02 JST 更新** — macOS の描画定量比較のみを RC から Stable `1.0.0` 公開前へ移す。RC の日英ノートには macOS と iOS Simulator のフレーム時間・ヒッチを未計測（UNMEASURED）と記し、描画予算の合格や実機性能を主張しない。その他の必須条件と macOS の描画予算は維持する。[統合契約 §10](v1/contract.ja.md#10-stable-と判定記録) · [#46](https://github.com/hiroakissh/StateObservationKit/issues/46) · [#67](https://github.com/hiroakissh/StateObservationKit/issues/67) · [#68](https://github.com/hiroakissh/StateObservationKit/issues/68)

**2026-12-28 08:52 JST 更新** — メンテナー承認により、macOS の必須描画定量比較のみを Stable `1.0.0` から `1.0.1` 公開前へ移す。[#46](https://github.com/hiroakissh/StateObservationKit/issues/46) は未完了のまま追跡する。1.0.0 の macOS と iOS Simulator の実画面提示に帰属するフレーム時間（p95/p99）・ヒッチ件数/時間は未計測（UNMEASURED）と明記し、ゼロ件、描画予算合格、他環境での代替、実機性能を主張しない。従来の iOS Simulator の計測上の制約、その他の必須条件、Mac の手法・予算は維持する。[統合契約 §10](v1/contract.ja.md#10-stable-と判定記録) · [#68](https://github.com/hiroakissh/StateObservationKit/issues/68)

- prerelease suffix を持つ `VERSION` でも、同じ自動 tag 作成ルールで扱えます。
- たとえば `VERSION=1.4.0-beta.1` を `main` へ PR merge すれば、tag `1.4.0-beta.1` が作成されます。
- stable 版へ進めるときは `VERSION` を `1.4.0` に更新し、再度 `develop -> main` を通します。
- 将来 beta を `main` と分離した channel で公開したくなっても、SemVer prerelease 形式に揃えておけば別 workflow へ分離しやすくなります。

## GitHub Settings

この運用を成立させるには、GitHub 側でも次を設定してください。

- default branch を `develop` に変更する
- `develop` と `main` を protected branch にする
- `main` への direct push を禁止し、PR merge のみにする

この設定により、「`develop` で検証してから `main` で release する」という流れを CI と運用の両方で固定できます。
