# Timer Example App

Run the example on macOS from the repository root.

```bash
swift run StateObservationKitTimerExample
```

- **Timer** uses one bounded clock effect. Pausing or resetting replaces the outstanding tick, and starting or resuming schedules a new one.
- **Form** converts field edits into intents and submits through a service protocol. The service reports success or failure as an internal event. The preview service accepts valid drafts and discards their contents. Form state follows its window. A production service owns persistence and the handling of retries when an earlier submission may have completed.
- **Sessions** shows independent A and B features and two screens for A. Open two windows to see the app-owned A update across both. Close A from the Sessions screen to end admission for all A consumers.
- **Document** is a temporary, single-window draft. Enter A, then append B. Check the live preview, Save, wait for Saved, change the text, then Reopen. Reopen discards unsaved edits and replaces the owner after decoding the saved JSON. Undo should show A and Redo should restore AB (history holds up to 32 edits). Append C, open Inspect and export, then Export text. The inspector uses a second session. Check that the shared UTF-8 file contains ABC. Return and Reopen to see AB again. The temporary folder is unique per window and is not restored across launches. Use synthetic text only.
