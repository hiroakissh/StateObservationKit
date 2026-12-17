# Phase Checklist

Use the integrated contract at `docs/v1/contract.ja.md` and the acceptance criteria in parent issue #35 and its children.

- Foundation — resolve conflicting design decisions and audit the released trace and release workflow.
- Alpha — validate the runtime across type, concurrency, SwiftUI, static analysis, Trace, and the bundled integration scenarios. Record comparable measurements and distinguish physical Apple devices from simulators.
- Beta and RC — incorporate the previous stage's findings and revisit each outstanding acceptance criterion.
- Stable — require a recorded Go decision supported by passed mandatory gates, including independent review and physical Apple device evidence where required.
