# Value suite: plan and tracking

The generators' open items ([generators.md](generators.md), Next steps) applied to the value suites, before the text
format resumes ([text-plan.md](text-plan.md), paused after its step 2). Chosen 2026-12-06: measure first, then
strengthen where the measure shows weakness.

**The measure is coverage, not mutation.** Mutation testing was the first choice and was refuted before it ran (log,
2026-12-06): each class of fault it finds has a faster, deterministic means here. Code the suite never runs: branch
coverage, one run of seconds. Code run but not checked: none, since every case asserts an exact outcome. Code run at
the wrong inputs: boundary classes taken from the representation's thresholds, which is how every survivor of the
earlier spike ([spike-mutation.md](spike-mutation.md)) was killed. Mutation stays as an occasional audit (step 7).

## Steps

| # | Step | Status | Evidence |
| --- | --- | --- | --- |
| 1 | Baseline: the library's branch coverage under the specification's suite alone, held as a ratchet in the library's CI; every uncovered branch classified | done | effect-quantity `pnpm coverage-spec` (vitest.spec.ts): 64.26% of branches (1,194 of 1,858), 70% of statements, 2.3 s; thresholds 70/64/52/72 in CI. The 664 uncovered branches: 353 text and codecs (the text plan), 135 out of the specification's scope (compiler, Schema, SI module), 103 operations the specification does not specify, 44 specified operations at inputs no case reaches, 29 API glue |
| 2 | **Every** item the suite does not reach, with no exemption and no allow list: 664 branch arms and 207 functions never called (871 items, from the baseline's coverage report). For each, the candidate to add to the specification (a case in a component, or a new component grounded in theory), or a proof it is unreachable and the library's simplification; then the cases added and the thresholds at 100% | in progress | every item pondered and placed once: [coverage-candidates.md](coverage-candidates.md), ledger [spec/findings/coverage.jsonl](../spec/findings/coverage.jsonl): 360 cases, 484 in 17 components (10 theory, 7 adapter contracts), 27 unreachable (removed from the library, 2026-12-06: branch coverage 65.01%); 14 inconsistencies judged against the standards (I1 to I14) |
| 3 | (merged into 2: the unspecified operations are items like any other) | merged | |
| 4 | Boundary classes from the representations' thresholds (TypeScript: 2^53, `number`/`bigint` switches, the 1,000-character input bound; Lean: its own), each threshold with the values below, at and above it | to do | |
| 5 | Differential testing: the TypeScript and Lean libraries on the same generated inputs, seeded, with no oracle | to do | |
| 6 | A covering-array strategy over the factors in [spec/groups.json](../spec/groups.json) (generators item 2), edge bias in sampling (item 3), a shrinker for failing orbits (item 4), each kept only if it raises coverage or finds a disagreement | to do | |
| 7 | Mutation as an audit, after 2 to 6, on a toolchain the mutation tool supports: the survivors name thresholds no one listed | to do | StrykerJS 10.1.1 fails on TypeScript 7 (`ts.parseConfigFileTextToJson is not a function`) |

## Log

- 2026-12-06: plan written around mutation testing (StrykerJS on the TypeScript library, the conformance test only).
- 2026-12-06: refuted before running: the classes of fault mutation finds have faster deterministic means (above);
  StrykerJS also fails on this toolchain. Replaced by coverage. Baseline measured and classified; held in the
  library's CI as thresholds that only rise.
- 2026-12-06: the rule set by the user: fix all missing coverage, no drift, no shrinking allow list; for each item,
  ponder what the specification should add. Step 2 widened to all 871 items; 3 merged into it.

- 2026-12-06: the 871 items pondered by area (five agents, each candidate probed on the library), merged by
  component, and the inconsistencies the probes revealed judged against the standards (SI Brochure, Knuth TAOCP,
  ISO 4217, IEEE 754, ECMA-262): 9 the library's, 4 the specification's gaps or contradictions, 1 both.

- 2026-12-06: the 27 unreachable items removed from the library (effect-quantity `fad2dcd`), each proof re-checked;
  two refuted (shift's zero, attempt's defect) and reclassified. Decisions D48 to D54 recorded. Next: the components.

<!-- reviewed at spec 0.10.0, content 5e2fce7d8fa75b7a -->
