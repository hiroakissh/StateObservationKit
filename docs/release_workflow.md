# Release Workflow

StateObservationKit separates `develop` as the integration branch and `main` as the release branch, with `VERSION` acting as the single source of truth for release tags. The branch strategy follows the same model.

## Branch Strategy

| Branch / Prefix | Role | Rules |
| --- | --- | --- |
| `develop` | default branch / integration branch | The main development baseline. Most pull requests should target this branch. |
| `feature/release-x.y.z` | stable release train branch | Cut from `develop` for a stable train and set `VERSION=x.y.z`. |
| `feature/release-x.y.z-beta.n` | prerelease train branch | Use for beta or prerelease trains and set `VERSION=x.y.z-beta.n`. |
| `feature/<topic>` / `fix/<topic>` / `docs/<topic>` | work branch | Regular work branches that can be cut from a release train branch. Do not reuse the `feature/release-...` prefix for them. |
| `main` | release branch | Accept only pull request merges from `develop`, and let the workflow release only pushes that are tied to a merged pull request. |

## Branch Roles

| Branch | Role | Rules |
| --- | --- | --- |
| `develop` | default branch / integration branch | The day-to-day baseline. `ci.yml` and `format.yml` run for pushes and pull requests targeting this branch, and this is the final validation stage. |
| `feature/release-x.y.z` / `feature/release-x.y.z-beta.n` | release train branch | Create it from `develop` and keep the branch suffix aligned with `VERSION`. `ci.yml` and `format.yml` run for pull requests into these branches and from them into `develop`. Pushes to release trains run `release-train-push.yml` for lightweight version governance and `format.yml`; full CI runs on the integration PR and `develop` push. |
| `main` | release branch | Accept only pull request merges from `develop`; after merge, `release-tag.yml` creates tags only for commits tied to a merged pull request. |

Existing tags use the `0.3.1` style without a `v` prefix, so this workflow keeps that format.

## VERSION Rules

- The release version lives in the repository-root `VERSION` file.
- `VERSION` must use `MAJOR.MINOR.PATCH` or `MAJOR.MINOR.PATCH-prerelease`.
- `feature/release-x.y.z` and `feature/release-x.y.z-beta.n` branches must keep the branch suffix aligned with `VERSION`.
- A merge into `main` creates a new annotated tag when `VERSION` differs from the previous `main` revision, or when `VERSION` is newly introduced and the same tag does not already exist.
- Prerelease labels such as `1.4.0-beta.1` are valid and are published as-is.

## Recommended Flow

1. Create `feature/release-x.y.z` for a stable train, or `feature/release-x.y.z-beta.n` for a prerelease train, from `develop`.
2. Update `VERSION` to the target release number on that release train branch.
3. Branch feature or fix work from the release train branch using regular names such as `feature/<topic>` or `fix/<topic>`, then merge those branches back into the release train branch.
4. Merge the release train branch into `develop` and use CI / format / review on `develop` as the final validation stage.
5. When `develop` is green, open a `develop -> main` pull request titled `Release x.y.z`. Use descriptive titles for individual PRs and list the included PRs and compatibility notes in the release PR.
6. After the merge into `main`, `release-tag.yml` creates the annotated tag and publishes a GitHub Release with generated notes. Prereleases use GitHub's pre-release status.

## Beta / Pre-release Outlook

**2026-12-22 09:56 JST** — The [release criteria in §10](v1/contract.ja.md#10-stable-と判定記録) move only the quantitative frame-time and hitch comparison on macOS and iOS Simulator (Release) from [#66](https://github.com/hiroakissh/StateObservationKit/issues/66) to [#67](https://github.com/hiroakissh/StateObservationKit/issues/67). Record both as unmeasured in the bilingual `0.6.0-beta.1` notes. Hitch counts are unknown. Make no physical iPhone performance or power claims. All other Beta requirements remain in force. That decision called for results from both environments in [#46](https://github.com/hiroakissh/StateObservationKit/issues/46) before publishing `1.0.0-rc.1`.

**Updated 2026-12-25 at 21:51 JST** — Quantitative native rendering remains required on macOS for RC and Stable. Use Release package tests, bundled app interactions, and CPU and live-allocation comparisons for the candidate on iOS Simulator. Report iOS Simulator frame times and hitches as unmeasured. See the [release criteria in §10](v1/contract.ja.md#10-stable-と判定記録) for the remaining requirements.

**Updated 2026-12-27 at 20:02 JST** — Move only the macOS quantitative native rendering requirement from RC to before publishing Stable `1.0.0`. The bilingual RC notes must report frame times and hitches on both macOS and iOS Simulator as unmeasured (UNMEASURED); do not claim rendering-budget compliance or physical-device performance. All other release gates and the macOS rendering budget remain unchanged. See [§10](v1/contract.ja.md#10-stable-と判定記録), [#46](https://github.com/hiroakissh/StateObservationKit/issues/46), [#67](https://github.com/hiroakissh/StateObservationKit/issues/67) and [#68](https://github.com/hiroakissh/StateObservationKit/issues/68).

**Updated 2026-12-28 at 08:52 JST** — The maintainer moves only the mandatory macOS quantitative native rendering comparison from Stable `1.0.0` to before publishing `1.0.1`. [#46](https://github.com/hiroakissh/StateObservationKit/issues/46) remains open. Report native frame times (p95/p99) and hitch counts/durations on both macOS and iOS Simulator as UNMEASURED in 1.0.0; neither a zero count nor a rendering-budget pass, substitution between environments, or physical-device performance is claimed. The prior iOS Simulator measurement limitation, all other release gates, and the original macOS measurement method and budgets remain unchanged. See [§10](v1/contract.ja.md#10-stable-と判定記録) and [#68](https://github.com/hiroakissh/StateObservationKit/issues/68).

- A prerelease `VERSION` works with the same automation path.
- For example, pull-request merging `VERSION=1.4.0-beta.1` into `main` creates the `1.4.0-beta.1` tag.
- To move from beta to stable, bump `VERSION` to `1.4.0` and repeat the `develop -> main` release step.
- If you later need a separate beta publishing channel, keeping prereleases in SemVer form now makes it straightforward to split that logic into a dedicated workflow.

## GitHub Settings

To make this workflow effective, configure GitHub with:

- `develop` as the default branch
- protected branches for both `develop` and `main`
- no direct pushes to `main`, only pull request merges

This keeps the "validate on `develop`, release from `main`" path enforced both operationally and through automation.
