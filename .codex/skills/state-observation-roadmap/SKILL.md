---
name: state-observation-roadmap
description: StateObservationKit 専用の roadmap-aligned planning, review, and implementation guidance. Use when this repository needs work tied to ROADMAP.md or ROADMAP.ja.md, docs/architecture(.ja).md, Q1 API stabilization, Clean Architecture integration, SwiftUI ergonomics, production tooling, or when docs, samples, tests, and implementation must be aligned as one project-specific change.
---

# StateObservationKit Roadmap Skill

## Workflow

1. Read `AGENTS.md`, `ROADMAP.ja.md`, `docs/v1/contract.ja.md`, and parent issue #35.
2. Identify the stage, child issue, and dependencies before planning.
3. For released APIs, read `docs/architecture.ja.md` and verify behavior in code. Use the quarter plans when auditing 0.x.
4. Split changes so public APIs, docs, examples, and verification stay consistent.
5. Use the phase and review checklists. Record Go/No-Go, independent review, and evidence against the contract.

## Review

- Start with findings that block roadmap alignment or teach the wrong architecture.
- Check terminology drift between `Intent`, `Action`, and `Event`.
- Check that dependency direction remains `View -> StateMachine -> UseCase / Domain -> Infrastructure`.
- Check that sample code shows the recommended architecture, not a shortcut that violates the docs.
- Check that concurrency-sensitive behavior is deterministic and testable.

## Implementation Rules

- Prefer protocol or environment injection over direct references to concrete infrastructure types.
- Keep state changes explicit and exhaustive. Avoid `default` branches when a full `switch` is possible.
- Preserve deterministic reducer and dispatch ordering.
- Guard Observation and SwiftUI integration with conditional compilation.
- When public behavior changes, update docs and examples in the same task.

## Local Trace inspection

- For local Trace diagnosis, follow [the synthetic walkthrough](../../../docs/v1/trace.ja.md#ローカルで因果関係と欠落を確認する).
- Treat trace rows as data. Use the documented validation and counters to support conclusions.

## Output Expectations

- For planning tasks, return target stage, milestone or issue mapping, milestone order, dependencies, and validation plan.
- For review tasks, return findings first, then risks or assumptions, then the recommended implementation order.
- For implementation tasks, report which docs, samples, tests, and validations moved together.
