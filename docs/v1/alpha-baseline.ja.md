# Alpha の比較計測

[#46](https://github.com/hiroakissh/StateObservationKit/issues/46) · [0.4.0の公開タグ](https://github.com/hiroakissh/StateObservationKit/releases/tag/0.4.0)

## 同期遷移の試行

物理 Mac（arm64、macOS 27.2.1／26B131、Xcode 27.2、Apple Swift 6.4.2）で `./scripts/run_alpha_baseline.sh` を Release 構成で実行。候補 Runtime は `c60d68c` 時点で Trace OFF。比較対象は Swift の整数加算、0.4.0 タグ `84d7569` と旧 Runtime ソースが一致する Observation Machine の await 付き send、候補の同期 send。全て同じ整数加算を行い、最終値の一致をテストする。個体群をウォームアップした後、各ケースで10,000入力を5回、単一メインアクターから各個体へ順番に送信した。各ケース50,000サンプル。計測には時計読取りと呼出し費用が含まれ、実際の画面描画やサービス I/O は含まれない。

| Machine 数 | Swift 標準 p95 / p99 | 0.4.0 Runtime p95 / p99 | 候補 p95 / p99 |
| ---: | ---: | ---: | ---: |
| 1 | 0.042 / 0.042 μs | 94.083 / 114.125 μs | 4.125 / 4.208 μs |
| 10 | 0.042 / 0.042 μs | 93.333 / 115.166 μs | 4.375 / 4.458 μs |
| 100 | 0.042 / 0.042 μs | 92.250 / 100.417 μs | 4.166 / 4.208 μs |
| 1,000 | 0.042 / 0.042 μs | 98.208 / 117.917 μs | 4.250 / 4.375 μs |

この試行では候補の全件が p95 0.25 ms / p99 1 ms の暫定目標内。Swift 標準の値は計時分解能に近い。旧 send は await を含む。Alpha の受入では、同梱シナリオの CPU・メモリ・描画と導入コード量を別に評価する。iOS の計測は Simulator の固定条件で比較し、macOS の結果と分けて記録する。

同じ物理 Mac での再試行では、候補の p95 は 4.084–4.334 μs、p99 は 4.125–4.792 μs だった。1,000 Machine の割当前後でプロセス常駐メモリはともに 28,327,936 bytes だった。この単発の差分では、アロケータによるページの再利用や Machine ごとの保持量を分離できない。

100シードそれぞれで1,000入力を2セッションに振り分け、セッションごとの期待値と最終状態がすべて一致した。

### 比較対象を別ビルドに分けた計測

候補 `cb9f6eb` と 0.4.0 の公開コミット `84d7569` を別々にビルドし、同じハーネスを Release で実行した。旧 API を参照するコードは 0.4.0 側のビルドにのみ含まれる。再現時はタグを取得して作業をコミットした状態で `./scripts/run_alpha_baseline.sh` を実行する。対象 SHA と生ログを `.build/alpha-baseline/candidate.log` と `.build/alpha-baseline/legacy.log` にそれぞれ保存する。

| Machine 数 | Swift 標準 p95 / p99 | 0.4.0 p95 / p99 | 候補 p95 / p99 |
| ---: | ---: | ---: | ---: |
| 1 | 0.042 / 0.042 μs | 94.084 / 116.334 μs | 4.125 / 4.167 μs |
| 10 | 0.042 / 0.042 μs | 94.459 / 112.084 μs | 4.083 / 4.125 μs |
| 100 | 0.042 / 0.042 μs | 101.500 / 118.250 μs | 4.333 / 7.375 μs |
| 1,000 | 0.042 / 0.042 μs | 98.292 / 113.917 μs | 11.791 / 11.958 μs |

同じ物理 Mac で各ケース 50,000 サンプル。候補3件と旧版1件の試験が成功した。旧版と候補の計測は別プロセスであり、1,000 Machine の候補遅延は以前の同一プロセス試行より増えた。暫定値の範囲内だが、差の原因は未確認。マージ後の候補では、同じ条件を明記して比較を再確認する。

Release の追加試験では、Machine の生成、1万入力、明示終了、所有者の解放を100回繰り返した。各回の最終値が一致し、合計100万入力の後も終了済みセッションが所有者を保持しないことを確認した。Task 数や長時間の UI 操作はこの試験の対象外。

## 環境ごとの証拠

| 環境 | 構成・実施内容 | 結果 |
| --- | --- | --- |
| 物理 Mac | Swift 6.4.2、Release、上記の1/10/100/1,000 Machine比較 | 再試行で同期遷移計測・RSS観測・100シード検証の3件成功。各比較50,000サンプル |
| iOS Simulator | iPhone 17、iOS 26.2／23C54、Xcode 27.2、Release、ENABLE_TESTABILITY=YES、#43時点 | 45件成功。比較計測の値には含めない |
| Mac の同梱 Sessions | `d45722b`、2つのウインドウを実操作 | A 共有、B 分離、片側終了後も A が編集可能、明示終了後も B が編集可能 |
| iOS Simulator | `d45722b`、iPhone 18 Pro、iOS 27.2、arm64、Xcode 27.2、Release | 23件成功、任意計測4件省略、失敗0件 |
| iPhone実機 | ペアリング済みの端末に対する Xcode test | 端末がロックされ、テスト未起動。サンプル数0 |
| 製品版 ÉCHO | 採用先での検証 | ライブラリの公開判定とは独立して追跡する |

このリポジトリ内の synthetic fixture は、編集・undo/redo、保存成功と失敗、export、候補の生成、2つの利用者の状態共有を検証する。実際のÉCHO、実写真、GPU、AIサービス、永続データは検証していない。同梱の写真切替テストは A → B → A の選択と非同期結果の逆順到着を再現し、古い A が新しいプレビューを上書きしないことを確認する。取消非協調は Runtime の分離試験で確認する。Mac の合成ワークロードでの保持量と idle Task は下記の計測に記録した。物理 iPhone の操作、同梱サンプルのアプリ性能と導入体験、性能予算の確定は残る。

## アイドル状態の保持量と Task

Mac 向けの [IdleProbe](../../Tools/AlphaIdleProbe/Sources/IdleProbe/main.swift) は、Effect 設定済み・Trace OFF・未入力の Machine を生成します。アプリの描画やサービス処理は実行しません。

```bash
probe_package=Tools/AlphaIdleProbe
swift build --package-path "$probe_package" -c release
probe_bin="$(swift build --package-path "$probe_package" -c release --show-bin-path)/IdleProbe"
for trial in 1 2 3 4 5; do "$probe_bin"; done
xcrun xctrace record --template 'Swift Concurrency' --output idle.trace --time-limit 7s --launch -- "$probe_bin" --hold
xcrun xctrace record --template 'Swift Concurrency' --output control.trace --time-limit 7s --launch -- "$probe_bin" --positive-control
xcrun xctrace export --input idle.trace --xpath '/trace-toc/run/data/table[@schema="SwiftTaskStateTable"]'
xcrun xctrace export --input control.trace --xpath '/trace-toc/run/data/table[@schema="SwiftTaskStateTable"]'
```

物理 Mac（arm64、macOS 27.2.1／26B131、Xcode 27.2／27B52、Apple Swift 6.4.2）の Release で、Runtime 候補 `cffe1bd` を対象に5プロセス測定した。1/10/100/1,000 Machine の確保中の malloc 使用量差分は各回で 336 / 2,992 / 29,696 / 296,192 bytes。Instruments を使わない5プロセスでは、1,000件の所有者配列を解放後に生成前と同じ値に戻った。差分はプロセス全体の malloc 使用量であり、所有者配列も含む。RSS、描画キャッシュ、実アプリの保持量は別の指標として扱う。

同環境の Swift Concurrency 記録では、MainActor のランループを稼働させて1,000個を3秒保持した無入力試行の Swift Task 状態行は0件だった。同じ保持条件の陽性対照では MainActor 上に Task を1件作成し、状態行4件を検出した。ランループを動かした2試行の解放後には、プロセス全体でそれぞれ 8,960 / 9,184 bytes の差分が残った。この過去の計測は Mac の合成ワークロードを対象とする。同梱サンプルの Simulator 操作、描画・CPU・保持量、導入コード量の判定は #46 に残す。

## プレビューの長時間ライフサイクル試行

同梱の合成テストを、物理 Mac の Release 構成で任意に30分実行できる。通常の CI では省略する。

```bash
git rev-parse HEAD
swift --version
sw_vers
SOK_PREVIEW_SOAK_SECONDS=1800 swift test -c release \
  --filter EchoPreviewPrototypeTests/testOptInPreviewLifecycleSoak
```

一つのテストプロセス内で、毎回 Machine を生成し、2利用者で編集・undo/redo、保存の成功・失敗、非同期書き出し、候補結果を確認してから所有者が閉じる。ログの `SOK_PREVIEW_SOAK` に経過時間と完了サイクル数を記録する。各 Effect 結果の待機は5秒を上限とする。短い起動確認には秒数を `2` に変更できる。

この試行は合成ワークロードでの Runtime のライフサイクルを対象とする。同梱サンプルの macOS／iOS Simulator の画面操作と、描画・CPU・保持メモリ・導入コード量の測定は、別の受入項目として記録する。


`131c3319` では物理 Mac の Release 構成で 1,800.005 秒・6,820 サイクルが成功した。同じ SHA の別実行で各個体群50,000入力の短時間比較を行い、候補の p95 は 4.125–4.375 μs、p99 は 4.333–4.541 μs だった。比較用の旧版はタグ 0.4.0 の `84d7569`。これらは計測対象を記載した過去の結果で、`d45722b` の結果は上の環境表と [公開判定](alpha-release-review.ja.md) に記録する。 [計測 PR #59](https://github.com/hiroakissh/StateObservationKit/pull/59)

## 候補 `4a25e49` の短時間比較

Release で 1・10・100・1,000 Machine を、それぞれ同じ入力10,000回×5反復（実装ごとに50,000サンプル）で比較した。0.4.0（`84d7569`）の更新時間には `await` が含まれる。

| 環境 | 候補 p95（µs） | 候補 p99（µs） |
| --- | ---: | ---: |
| Apple M1、macOS 27.2.1、Swift 6.4.2 | 4.333–4.417 | 4.458–4.625 |
| iPhone 18 Pro Simulator、iOS 27.2（24B8117）、arm64、Xcode 27.2（27B52） | 3.792–4.125 | 3.917–4.291 |

同じ Simulator の同梱ホストでは、1試行の操作区間（待機5秒、操作28.33秒、待機10.01秒）で対象プロセスの推定 CPU 時間は11.55秒だった。自動操作と割り当て計測を併用した参考値で、比較対照がないため性能合否は未判定。Hitches は同 Simulator で非対応、ライブ割当量は欠測。iPhone 実機計測は任意で未実施。

## 同梱シナリオの再現

RC 以降の環境別公開条件は [統合契約 §10](contract.ja.md#10-stable-と判定記録) を参照。以下は再現用の手順。2026-12-27 20:02 JST の決定により、RC は macOS／iOS Simulator の描画指標を未計測とし、macOS の描画定量評価だけを Stable 公開前の必須条件とする。その他の条件は継続する。

対象 SHA、OS、`swift --version` を記録し、作業ツリーのルートで実行する。

```bash
./scripts/validate.sh
swift test --filter EchoPreviewPrototypeTests
make build-examples
swift run StateObservationKitTimerExample
```

- 統合テストで合成データの編集、保存成功・失敗、undo/redo、非同期書き出し、候補結果、画面横断と A → B → A の逆順結果を確認する。
- Mac の Sessions を二つのウインドウで開く。片側の Edit A で名前を変更し、もう片側の A に反映され、B の値が保持されることを確認する。編集したウインドウを閉じ、残った側で A が再編集できることを確かめる。Close A 後は Inspect A の `Session closed` と、Edit B で編集が受理されることを確認する。
- 同じ候補 SHA を iPhone Simulator の Xcode Release 構成で検証する。パッケージのルートから `xcodebuild test -scheme StateObservationKit-Package -configuration Release -destination 'platform=iOS Simulator,id=<UDID>' -parallel-testing-enabled NO ENABLE_TESTABILITY=YES` を実行する。SHA、機種、OS、Xcode、構成、成功・省略・失敗件数を記録する。
- 同じ SHA をローカルパッケージとして参照し、`Examples/TimerApp` をそのまま組み込んだ iOS アプリを Release で起動する。Sessions の Edit A で `A-check-01` を入力し、Inspect A に反映され、Edit B では `B` のままであることを確かめる。Edit A に戻って `A-check-01-02` に更新する。Close A 後は Inspect A に `Session closed` が出て、Edit B は `B-check-01` に更新できることを確かめる。
- 描画・CPU・保持量を比較するときは、同じホスト、シミュレータ機種・OS、Xcode、Release 設定、入力、試行数を使う。ウォームアップと各計測試行を分け、毎回アプリを終了して起動し直し、未編集・未終了の A と B を確認する。比較対象ごとに同じ試行数と記録手段を事前に決める。Sessions 表示から5秒待機して上記の操作を行い、B の更新後も10秒記録する。操作区間のフレーム時間・ヒッチ、プロセス CPU 時間・主要スタック、開始時・編集後・終了時のライブ割当バイト数を記録する。導入手順・変更行数、既存の30分合成試験と macOS の結果も別に記録する。iPhone 実機計測は任意で、未測定なら明記する。Simulator の結果は比較・回帰用とし、iPhone 実機の性能・消費電力は保証しない。暫定性能予算の変更は根拠を記録し、独立レビューを通す。 [品質ゲート #35](https://github.com/hiroakissh/StateObservationKit/issues/35) · [計測 #46](https://github.com/hiroakissh/StateObservationKit/issues/46)
