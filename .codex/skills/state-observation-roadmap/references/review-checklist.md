# Review Checklist

## Terminology

- Is `Intent`, `Action`, and `Event` usage consistent?
- If architecture language uses `Intent`, does the public API still describe `Action` correctly?

## Architecture

- Does View depend on Application, Application on Domain and service protocols, and Infrastructure on those protocols? Are implementations wired at the composition root?
- Is a machine directly referencing infrastructure that should be injected?
- Does sample code teach the intended architecture?

## API and Behavior

- Is the machine boundary still the only place where state changes are committed?
- Are invalid transitions, follow-up transitions, and error behavior explicit?
- Does the API preserve deterministic ordering for concurrent or async paths?

## Docs and Samples

- Do README, roadmap, architecture docs, usage docs, and samples agree?
- Do examples compile against the current API in principle?
- Is aspirational behavior marked as such when it is not implemented yet?

## Tests

- Do tests cover invalid transitions, effect failures, ordering, and mocks?
- Is a test relying on arbitrary `sleep` where a deterministic completion signal should exist?
- If public behavior changed, was the validation command updated accordingly?

## 1.0 release evidence

- Verify ownership, internal Event restrictions, bounds on effects and trace, and callback reentry against `docs/v1/contract.ja.md`.
- Check that tracing is off by default and records no arbitrary payload.
- Record independent review, the exact CI head, and physical device evidence separately from simulator evidence.
