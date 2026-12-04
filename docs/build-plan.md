# Build plan

By dependency, not by story. Each step's status is as of spec 0.2.1 (spec/version.json).

1. **The specification as data** (`spec/`): structure, groups, operations with equivariance and laws, choices,
   extensions, with schemas. units-golden's `groups.json`, `choices.json` and features are drafts of it.
   Canonical JSON with JSON Schema is the only form; interpreters read it directly.
   *Status:* in `spec/`; schemas for the cases and the regressions; the spec files themselves have none, held instead
   by the drift checks (D25, D27).
2. **The profile**: schema, URI, validation, explanation, and the suite cut by profile.
   *Status:* URIs and the cut done (`profiles/`, suites.lock); no profile schema; its operations, version and
   representations checked by the drift checks.
3. **The oracle**: the Lean definitions of layers 1–3, the laws proven, emitting seed outcomes; it replaces
   `tools/operations.py` (in units-golden).
   *Status:* the oracle evaluates every capability; its laws are checked on every generated instance, none proven yet.
4. **The generators and one interpreter**: the groups as data, a fast-check interpreter first; orbits checked
   against their seed, no oracle needed.
   *Status:* the generator, in Lean, done ([`QuantitySpec/Generate.lean`](../QuantitySpec/Generate.lean)); interpreters live with the libraries, not here.
5. **The checker, extended**: profile cut, alternatives side by side, version diffs, shrinking into the ratchet,
   mutation score.
   *Status:* the profile cut and version locks (suites.lock); version diffs by hand (CHANGELOG.md); mutation score
   from one spike (docs/spike-mutation.md); no shrinking tool.
6. **The persistence format** and its cases.
   *Status:* described (docs/persistence.md); no cases yet.
7. **The registry and the brief**, the brief checked against `spec/`.
   *Status:* the brief written (AGENTS.md, llms.txt), its paths checked; no registry.

## First proof of the system

Steps 1–5 on today's operations, with the historic bugs (failure-classes.md) reintroduced as mutants: all killed
through the layered suite, in TypeScript and Lean, under two profiles (`quotients: exact`, `decimal-in-base`), with
a small fraction of the 6,748 flat cases. Extensions then come one at a time, each with its feature, its cases and its
refusals.

<!-- reviewed at spec 0.2.3, content be6af23c2fdb17f6 -->
