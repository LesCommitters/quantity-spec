# Architecture: one specification, everything else derived

```
                 spec/ (the source of truth, versioned)
   structure · groups · operations · choices · extensions · data (cited) · cost
        │            │                  │                    │
     ORACLE       PROFILE           GENERATORS          PERSISTENCE FORMAT
   Lean: evaluates schema + URI;    group presentations  envelope: profile URI,
   any case or    validate, diff,   and strategies as    requires [compat |
   expression on  explain (quotes   data; one property-  ro_compat | incompat];
   values; laws   each trade-off)   testing interpreter  fail-closed reader rule;
   proven                           per language         its own conformance cases
        └────────────┴──────────────────┴────────────────────┘
                                 SUITE
     seeds (outcomes from the oracle) + orbits (from the generators) + ratchet
     (frozen counterexamples); cut by a profile; levels per feature
                 ┌─────────────────┴──────────────────┐
              CHECKER                              REGISTRY
   grades results against a profile;     implementations: profile claims,
   alternatives side by side; version    levels checked, mutation score,
   diffs; shrinks a failure to a case    cost figures
                 └─────────────────┬──────────────────┘
                                 BRIEF
     AGENTS.md, llms.txt, checked against spec/: domain questions → profile →
     cut → representation → tests → persistence
```

## Components

| Component | Reads | Produces |
| --- | --- | --- |
| spec/ | (authored) | structure, groups, operations with equivariance and laws, choices, extensions, data, cost |
| Bindings | spec/, a profile | the specification and the chosen profile as typed values in TypeScript, Lean, Python, …, round-tripped to JSON |
| Oracle | spec/ structure and operations | the outcome of any case or expression on values |
| Profile | spec/ | a validated selection; the suite cut; explanations quoting trade-offs |
| Generators | spec/ groups | orbit cases on demand, seeded and shrinkable, per language |
| Persistence format | spec/, profile | envelope rules and their conformance cases |
| Suite | oracle, generators, ratchet | seeds, orbits, regressions, by level and feature |
| Checker | suite, profile, results | levels reached, side-by-side alternatives, version diffs, shrunk counterexamples |
| Registry | checker | claims checked, mutation scores, costs, filtered by profile |
| Brief | spec/, registry | guidance for a developer or an AI assistant |

## User stories as routes

| Stories | Route |
| --- | --- |
| Discover (1–3) | brief → spec summary → examples, which are seed cases |
| Configure (4–6) | brief → profile (validate, explain) → checker (side by side) → registry (by profile) |
| Use (7–9) | the library, conformant because the suite cut by its profile passes |
| Persist (10–13) | persistence format → its cases; profile diff between versions |
| Audit (14–16) | oracle → registry (mutation score) → checker (shrinks to the ratchet) |
| Implement (17–20) | spec → generators and an interpreter → suite by levels → registry claims |
