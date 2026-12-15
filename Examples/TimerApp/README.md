# Timer Example App

Run the example on macOS from the repository root.

```bash
swift run StateObservationKitTimerExample
```

- **Timer** uses one bounded clock effect. Pausing or resetting replaces the outstanding tick, and starting or resuming schedules a new one.
- **Form** converts field edits into intents and submits through a service protocol. The service reports success or failure as an internal event. The preview service accepts valid drafts and discards their contents. Form state follows its window. A production service owns persistence and the handling of retries when an earlier submission may have completed.
- **Sessions** shows independent A and B features and two screens for A. Open two windows to see the app-owned A update across both. Close A from the Sessions screen to end admission for all A consumers.
