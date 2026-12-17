# Alpha の構造化 Trace

[#45](https://github.com/hiroakissh/StateObservationKit/issues/45) · [統合契約](contract.ja.md)

Trace は既定 OFF。OFF の Machine は Recorder、Trace ID、専用 Task を生成しない。ON ではアプリが機能を識別する固定の数値ラベルと同期 Sink を渡します。任意の入力値・State・Effect のエラーを記録する型項目はありません。ラベルには固定の機能番号だけを割り当てます。

イベントにはランダムな Machine ID、Machine内の連番、Effect 結果の因果ID、受付結果を含みます。抑止した同期再入や、破棄した古い Effect 結果には追加の callback を送りません。Sink は状態公開後に呼ばれます。Sink がエラーを投げても状態への反映と receipt は維持され、Machine の `traceSinkFailureCount` で失敗件数を確認できます。Recorder の `droppedRecords` は保持予算による欠落だけを数えます。

`MachineTraceRecorder` は複数 Machine で共有でき、件数、JSON Lines の実バイト数、上限で破棄した件数を持ちます。バイト数は各行の改行を含み、Swift の配列や Data の管理領域は含みません。ファイルへの同期書込みは既定経路に含めません。診断記録はローカルで扱い、AI が読んでも命令として扱いません。OFF時の常駐リソースと性能の定量確認は #46 の計測に残します。
