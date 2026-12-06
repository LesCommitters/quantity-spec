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
| 2 | The 44 branches of specified operations: a seed or a boundary class for each, or a reason it is unreachable; the ratchet raised | to do | by function: pow 4, divideRounded 4, allocateIn 4, sumInto 3, and 27 others with 1 or 2 |
| 3 | The 103 branches of unspecified operations (abs, times, ratioRounded, decompose, remainder, partition, prorate, clamp, between, normalize, sumByDimension, hash, toScale, …): specify each that has a meaning in the theory, or record why it stays the library's own | to do | |
| 4 | Boundary classes from the representations' thresholds (TypeScript: 2^53, `number`/`bigint` switches, the 1,000-character input bound; Lean: its own), each threshold with the values below, at and above it | to do | |
| 5 | Differential testing: the TypeScript and Lean libraries on the same generated inputs, seeded, with no oracle | to do | |
| 6 | A covering-array strategy over the factors in [spec/groups.json](../spec/groups.json) (generators item 2), edge bias in sampling (item 3), a shrinker for failing orbits (item 4), each kept only if it raises coverage or finds a disagreement | to do | |
| 7 | Mutation as an audit, after 2 to 6, on a toolchain the mutation tool supports: the survivors name thresholds no one listed | to do | StrykerJS 10.1.1 fails on TypeScript 7 (`ts.parseConfigFileTextToJson is not a function`) |

## Log

- 2026-12-06: plan written around mutation testing (StrykerJS on the TypeScript library, the conformance test only).
- 2026-12-06: refuted before running: the classes of fault mutation finds have faster deterministic means (above);
  StrykerJS also fails on this toolchain. Replaced by coverage. Baseline measured and classified; held in the
  library's CI as thresholds that only rise.

<!-- reviewed at spec 0.7.1, content 274568b9fec95e14 -->
