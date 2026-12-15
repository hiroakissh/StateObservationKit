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

この試行では候補の全件が p95 0.25 ms / p99 1 ms の暫定目標内。Swift 標準の値は計時分解能に近い。旧 send は await を含む。1.0 の受入には、同じ試験を iPhone 実機でも行い、実使用の CPU・メモリ・描画・コード量を別に計測する必要がある。

## 環境ごとの証拠

| 環境 | 構成・実施内容 | 結果 |
| --- | --- | --- |
| 物理 Mac | Swift 6.4.2、Release、上記の1/10/100/1,000 Machine比較 | 1件成功。各比較50,000サンプル |
| iOS Simulator | iPhone 17、iOS 26.2／23C54、Xcode 27.2、Release、ENABLE_TESTABILITY=YES、#43時点 | 45件成功。比較計測の値には含めない |
| iPhone実機 | ペアリング済みの端末に対する Xcode test | 端末がロックされ、テスト未起動。サンプル数0 |
| 実際のÉCHO | 代表機能での統合、写真切替・逆順、30分操作、性能と導入コード量 | 未実施 |

このリポジトリ内の synthetic fixture は、編集・undo/redo、保存成功と失敗、export、候補の生成、2つの利用者の状態共有を検証する。実際のÉCHO、実写真、GPU、AIサービス、永続データは検証していない。逆順・取消非協調は Runtime の分離試験で一部検証済み。アプリ上の写真切替とは区別する。メモリ、idle 時の Task 数、100シード、30分操作は未計測・未完了なので性能予算の確定は保留する。
