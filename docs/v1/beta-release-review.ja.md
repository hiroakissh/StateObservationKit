# 0.6.0-beta.1 の検証記録

判定は**保留**。実測対象は基点 `30d451cba56b33deca68c69af7640406ee35b0a7`、測定時の index ツリー `619c09a96105ae97152da727814c2b5d5348a368`。先行 iOS 30分試験と逆順テストは文書追加前の `c0947097dee48667d8aebbc983a428231e1906ca`。両ツリーのソース、同梱サンプル、テストは同じ。独立レビューで実測ツリーとのコード同一性と計測条件を確認し、公開を阻む指摘はなかった。最終候補での必須 CI、公開 Git SHA からの利用側確認、および #66 の公開判定を残す。 [#66](https://github.com/hiroakissh/StateObservationKit/issues/66)

## 代表操作

Xcode 27.2（27B52）、Release、arm64。実画面では同一ウインドウ内で、編集、保存、未保存変更、再読込での復元、Undo／Redo、別セッションの Inspector からの書き出し、保存済み状態への再読込を繰り返した。所要時間は単調時計で最初の操作から最後の完了まで。最終サイクルの保存 JSON とエクスポートの UTF-8 バイト列・更新時刻を検査した。

| 環境 | 実画面の30分試験 | 最終保存／書き出し |
| --- | ---: | --- |
| iPhone 18 Pro Simulator、iOS 27.2（24B8117） | 43サイクル、1,800.67秒 | `A43-B`／`A43-BC` |
| Apple M1、macOS 27.2.1（26B131） | 29サイクル、1,814.27秒 | `A29-B`／`A29-BC` |

A→B→A の選択に対して B、新しい A、古い A の順で結果を届ける既存の統合テストは、Mac と Simulator の Release で各1件成功した。Inspector に新しい A が残ることを確認した。この証拠は合成統合テストで、Document の30分試験に写真・候補選択の UI は含まれない。Mac の Document 3件と Form 2件の短い Release 回帰、および同梱アプリの Release ビルドも成功した。

## CPU とライブ割当

同じ Document 画面、状態遷移関数、ファイル actor、入力と操作順序を使い、候補 Runtime と純 SwiftUI の `@Observable` 対照で比較した。機能の一致と出力ファイルを各1回確認してから測定した。対照は共通の型と遷移関数を使い、Machine の実行機構を起動しない。CPU とライブ malloc は別々に各構成3試行。各試行でプロセスを起動し直し、候補→対照、対照→候補、候補→対照の順で進めた。Mac は逆順から始めた。

待機5秒、操作窓75秒、追加待機10秒。75秒は未計測の Mac スモークに約62秒かかったため、比較の採取前に両環境に適用した。CPU は操作窓のプロセス user+system 時間。保持量は全 malloc ゾーンの使用中バイトを開始・操作窓終了・追加待機終了で採り、表には開始から追加待機終了までの増分の中央値を示す。各群の生値は表の直下に記載する。

| 環境 | CPU 中央値、候補／対照 | ライブ malloc 増分中央値、候補／対照 |
| --- | ---: | ---: |
| iOS Simulator | 14.457／14.744秒（−1.95%） | 9,439,488／9,461,984 B（−22,496 B） |
| macOS | 6.068／6.004秒（＋1.06%） | 2,530,112／2,577,200 B（−47,088 B） |

- iOS（候補／対照）CPU は 14.396・14.457・14.523／14.792・14.744・14.546秒。ライブ malloc 増分は 9,439,488・9,666,800・9,396,016／9,578,688・9,391,504・9,461,984 B。
- macOS（候補／対照）CPU は 5.973・6.068・6.071／5.925・6.004・6.058秒。ライブ malloc 増分は 2,521,872・2,587,168・2,530,112／2,779,712・2,516,064・2,577,200 B。

独立レビューで、今回の Document 操作窓におけるプロセス単位の Beta 判定基準として、CPU ＋10% およびライブ malloc 増分差 ＋512 KiB を採用した。macOS と iOS Simulator は両基準を満たした。ライブ malloc は計測アプリのプロセス全体を対象とし、アイドル状態、リークや Machine 単体の保持量の判定には使わない。描画、実機性能、消費電力の評価は含まない。

初回 Mac スモークでは TextField がラベルを公開せず、アプリの Document ウインドウ内に限定した選択に修正した。XCTest が成功した後、Foundation の実際の一時ディレクトリから試行の新しいファイルを検証した。Mac の最初の比較は、計測通知がアクセシビリティの `value` にあり、`label` を待って失敗した。Mac テストのみ `value` を読むように修正し、再実行した全試行を採用した。ソースと判定条件は維持した。

## 再現手順と DX

1. 候補をクリーンに取得し、SHA、OS ビルド、Xcode、構成を記録する。Mac の同梱アプリは `swift run -c release StateObservationKitTimerExample` で起動する。Simulator は同じローカルパッケージと `Examples/TimerApp` を参照する iOS ホストを Release で使う。
2. **Document** でサイクル番号付きの `A<n>-` と B を順に入力し、保存が完了するまで待つ。X を加えて再読込し `A<n>-B`、Undo で `A<n>-`、Redo で `A<n>-B` を確認する。C を追記し **Inspect and export** → **Export text**、戻って再読込する。再読込した本文は `A<n>-B`、書き出しは末尾改行のない `A<n>-BC`。30分試験は新しいサイクルへ間を空けず進み、1,800秒を過ぎて最初に完了したサイクルで止める。
3. 比較用ホストは候補・対照の状態管理だけを切り替える。プロセス CPU は `getrusage(RUSAGE_SELF)`、ライブ使用中バイトは `malloc_zone_statistics(nil, …)` の `size_in_use` を使う。ベースライン採取と計測ファイル保存を UI テストに通知し、単調時刻で操作が窓内に収まることを検証する。片方の機能不一致、窓外の操作、測定欠損、非有限値、CPU 対照の中央値0以下は判定対象外とする。
4. 逆順結果は `swift test -c release --filter EchoPreviewPrototypeTests.testSwitchingAssetsKeepsNewPreviewWhenOlderResultArrivesLast`。Simulator はパッケージの Xcode `StateObservationKit-Package` スキームの Release で同じ XCTest を選ぶ。
5. 利用側は空の SwiftPM パッケージに README の Counter を転記し、候補を依存に指定して Release ビルド・テストを行う。隔離したローカル依存の試行では、初期化、マニフェスト設定、転記、テスト追加、検証の5工程を実行し、テスト1件が成功した。非空行はマニフェスト16、README 例20、テスト5。公開 Git から取得できる候補 SHA で同じ確認を行い、解決した SHA、工程数、追加行数、つまずきを記録する。

macOS と Simulator のフレーム時間・ヒッチは未測定。描画予算の合否は不明で、該当する定量比較だけを RC 公開前へ移した。必須 CI、独立レビュー、非描画の確認、正式タグと GitHub Release の確認は従来どおり。 [#46](https://github.com/hiroakissh/StateObservationKit/issues/46) · [#67](https://github.com/hiroakissh/StateObservationKit/issues/67) · [統合契約](contract.ja.md)
