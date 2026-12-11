# Architecture: one specification, everything else derived

```
                 spec/ (the source of truth, versioned)
   structure · groups · operations · choices · capabilities · data (cited) · cost
        │            │                  │                    │
     ORACLE       PROFILE           GENERATORS          PERSISTENCE FORMAT
   Lean: evaluates schema + URI;    group presentations  envelope: profile URI,
   any case or    validate, diff,   and strategies as    requires [compat |
   expression on  explain (quotes   data; one property-  ro_compat | incompat];
   values; laws   each trade-off)   testing interpreter  fail-closed reader rule;
   checked                          per language         its own conformance cases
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
     AGENTS.md, llms.txt, its paths checked: domain questions → profile →
     cut → representation → tests → persistence
```

## Components

The target design; the status is at the current version (spec/version.json; docs/build-plan.md gives the order).

| Component | Reads | Produces | Status |
| --- | --- | --- | --- |
| spec/ | (authored) | structure, groups, operations with equivariance and laws, choices, capabilities, data, cost | built; held by the drift checks |
| Oracle | spec/ structure and operations | the outcome of any case or expression on values | built (Lean); laws checked by generation, none proven |
| Profile | spec/ | a validated selection; the suite cut; explanations quoting trade-offs | the cut and URIs built; no validator or explainer |
| Generators | spec/ groups | orbit cases on demand, seeded and shrinkable, per language | one generator, in Lean, not shrinking; none per language |
| Persistence format | spec/, profile | envelope rules and their conformance cases | described (docs/persistence.md); no cases |
| Suite | oracle, generators, ratchet | seeds, orbits, regressions, by level and feature | built; validated, locked, released |
| Checker | suite, profile, results | levels reached, side-by-side alternatives, version diffs, shrunk counterexamples | not built (suites.lock and CHANGELOG.md stand in for version diffs) |
| Registry | checker | claims checked, mutation scores, costs, filtered by profile | not built |
| Brief | spec/, registry | guidance for a developer or an AI assistant | written (AGENTS.md, llms.txt) |

## User stories as routes

| Stories | Route |
| --- | --- |
| Discover (1–3) | brief → spec summary → examples, which are seed cases |
| Configure (4–6) | brief → profile (validate, explain) → checker (side by side) → registry (by profile) |
| Use (7–9) | the library, conformant because the suite cut by its profile passes |
| Persist (10–13) | persistence format → its cases; profile diff between versions |
| Audit (14–16) | oracle → registry (mutation score) → checker (shrinks to the ratchet) |
| Implement (17–20) | spec → generators and an interpreter → suite by levels → registry claims |
| Domains (21–25) | brief → capabilities page → profile → the suite's cases of that capability |
| Implement (26) | capabilities page, built from spec/ and checked current |

<!-- reviewed at spec 0.10.0, content b323b54ac46894f4 -->
