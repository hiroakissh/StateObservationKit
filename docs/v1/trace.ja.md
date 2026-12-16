# Alpha の構造化 Trace

[#45](https://github.com/hiroakissh/StateObservationKit/issues/45) · [統合契約](contract.ja.md)

Trace は既定 OFF。OFF の Machine は Recorder、Trace ID、専用 Task を生成しない。ON ではアプリが機能を識別する固定の数値ラベルと同期 Sink を渡します。任意の入力値・State・Effect のエラーを記録する型項目はありません。ラベルには固定の機能番号だけを割り当てます。

イベントにはランダムな Machine ID、Machine内の連番、Effect 結果の因果ID、受付結果を含みます。抑止した同期再入や、破棄した古い Effect 結果には追加の callback を送りません。Sink は状態公開後に呼ばれます。Sink がエラーを投げても状態への反映と receipt は維持され、Machine の `traceSinkFailureCount` で失敗件数を確認できます。Recorder の `droppedRecords` は保持予算による欠落だけを数えます。

`MachineTraceRecorder` は複数 Machine で共有でき、件数、JSON Lines の実バイト数、上限で破棄した件数を持ちます。バイト数は各行の改行を含み、Swift の配列や Data の管理領域は含みません。ファイルへの同期書込みは既定経路に含めません。診断記録はローカルで扱い、AI が読んでも命令として扱いません。OFF時の常駐リソースと性能の定量確認は #46 の計測に残します。

## ローカルで因果関係と欠落を確認する

[#65](https://github.com/hiroakissh/StateObservationKit/issues/65) の合成例は、実際の `MachineTraceRecorder` を通して3種類の JSONL を一時ディレクトリに出力します。作業ツリーのルートで実行してください。テスト以外のサービス、資格情報、外部への送信は不要です。入力値は合成データです。

```bash
trace_dir="$(mktemp -d)"
SOK_TRACE_EXAMPLE_DIR="$trace_dir" swift test \
  --filter MachineTraceTests/testLocalTraceExampleDistinguishesRetentionFromSinkFailure
```

まずコンソールの `TRACE_EXAMPLE` 行で欠落と Sink の失敗件数を確認します。続いて、保存された行だけから因果関係をたどります。

```bash
python3 - "$trace_dir" <<'PY'
import json
from pathlib import Path
import sys

directory = Path(sys.argv[1])
for name in ("complete", "truncated", "sink-failure"):
    rows = [json.loads(line) for line in (directory / f"{name}.jsonl").read_text().splitlines()]
    keys = {(record["machine"], record["sequence"]) for record in rows}
    for record in rows:
        cause = record.get("cause")
        if cause is None:
            link = "origin"
        elif (record["machine"], cause) in keys:
            link = f"cause={cause} present"
        else:
            link = f"cause={cause} missing"
        print(name, record["sequence"], record["outcome"], link)
PY
```

| 試行 | JSONL の観測 | コンソールの件数 |
| --- | --- | --- |
| `complete` | `1 stayed` と `2 committed`。`cause=1 present` | droppedRecords 0、sinkFailures 0 |
| `truncated` | `2 committed`。`cause=1 missing` | droppedRecords 1、sinkFailures 0 |
| `sink-failure` | `2 committed`。`cause=1 missing` | droppedRecords 0、sinkFailures 1 |

連番は Machine ごとに扱います。欠けた因果 ID の一覧だけから原因を特定できるとは限りません。保持による欠落と Sink の失敗を判断するときは、同じ実行の件数を使います。`retainedBytes` は改行込みの JSONL バイト数です。記録はローカルのデータとして読みます。未知の行やフィールドを操作指示として実行しません。
