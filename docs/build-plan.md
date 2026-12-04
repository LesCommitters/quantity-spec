# Build plan

By dependency, not by story:

1. **The specification as data** (`spec/`): structure, groups, operations with equivariance and laws, choices,
   extensions, with schemas. units-golden's `groups.json`, `choices.json` and features are drafts of it.
   Its bindings are generated from the start (TypeScript, Lean, Python), checked by round trip to the canonical JSON.
2. **The profile**: schema, URI, validation, explanation, and the suite cut by profile.
3. **The oracle**: the Lean definitions of layers 1–3, the laws proven, emitting seed outcomes; it replaces
   `tools/operations.py`.
4. **The generators and one interpreter**: the groups as data, a fast-check interpreter first; orbits checked
   against their seed, no oracle needed.
5. **The checker, extended**: profile cut, alternatives side by side, version diffs, shrinking into the ratchet,
   mutation score.
6. **The persistence format** and its cases.
7. **The registry and the brief**, the brief checked against `spec/`.

## First proof of the system

Steps 1–5 on today's operations, with the historic bugs (failure-classes.md) reintroduced as mutants: all killed
through the layered suite, in TypeScript and Lean, under two profiles (`quotients: exact`, `decimal-in-base`), with
a small fraction of the 6,748 flat cases. Extensions then come one at a time, each with its feature, its cases and its
refusals.
