# quantity-spec

How to derive conformant libraries of exact quantities (mathematics, physics, economics) from one correctly
engineered specification.

The libraries this serves exist in Lean 4 and TypeScript, with a shared conformance dataset (units-golden). This
repository consolidates the strategy settled on 2026-12-04: what the specification is, what is derived from it, and
in which order to build it.

## The strategy in one page

1. **The specification, top-down.** Each layer constrains only those below it.
   1. *Value structure* (mathematics): quantities form a field graded by the dimension group (ℤ^B, or ℚ^B as a
      choice), with kinds of quantity as a finer grading, affine spaces for points (temperatures, times, dates), and
      a number ladder (decimal, rational, symbolic), symbols approximated only on demand, to a stated precision.
   2. *Symmetry groups* (physics), in the mathematical sense: G₁ change of unit, (ℚ>0)^B acting by the character
      λ^d; G₂ change of origin, on points; G₃ permutations of symmetric operations; and each operation's own
      symmetries (sign reflection (the mirrored mode: floor and ceil, half-floor and half-ceil exchange; the others are their own mirror), translation by whole quanta (floor, ceil, half-floor, half-ceil; half-even and half-odd by an even number of quanta only; the sign-defined modes to-zero, from-zero, half-to-zero, half-from-zero by none), scaling and permutation of allocation ratios).
   3. *Operations* as equivariant morphisms of the structure, with their laws and an order of precedence for refusal
      reasons.
   4. *Choices*: only where layers 1–3 leave a decision; each alternative well defined on values, each with its
      trade-off.
   5. *Data*: vocabularies with cited factors (BIPM, NIST), currency rates with dates, calendars; versioned.
   6. *Cost model*: bounds stated on the value-normal size.
2. **A profile is what everything selects**: operations, choices, capabilities, vocabulary version, specification
   version, under a versioned URI. The test suite is cut from the specification by the profile, mechanically.
3. **Persistence**: a stored value (or an envelope) carries its `profile` and `requires: [features]`, each feature
   `compat`, `ro_compat` or `incompat`; a reader hydrates only what its profile covers and refuses the rest (fail
   closed).
4. **The oracle** executes layers 1–3 and nothing else: one Lean module, the laws proven, the factors cited. It is
   neither a library nor a spike. No second oracle: the libraries are the independent versions (decisions.md, D5).
5. **Tests in layers**: seeds (expected outcomes from the oracle), generators for every group (orbit cases need no
   oracle: same outcome as the seed), one property-testing interpreter per language, and a ratchet of frozen, shrunk
   counterexamples. Adequacy is measured by mutation score, starting with the historic bugs.
6. **Representations are free**: any encoding whose map to values is a morphism, whose fibres pass the generators,
   and whose costs meet the model. Users select operations, choices and observers, never groups: the groups are
   fixed by the physics, and a representation only trades cost.
7. **The specification exposes itself**, not only its tests: the structure, groups, operations, choices, data and
   any selected profile are canonical JSON (with JSON Schema), and the generators of the test data are part of it.
   Anyone may write an interpreter, a generator or a library in any language against that JSON, without reading
   another library's code.
8. **An AI brief** (`AGENTS.md`, `llms.txt`) guides a developer from domain questions to a profile, the suite cut,
   a representation, the tests and persistence; it is checked against the specification so it cannot drift.

## Documents

- [docs/choosing.md](docs/choosing.md): the tables to choose from: precision (in the profile, changes outcomes),
  representation (in the implementation, changes cost only), dimension.
- [docs/architecture.md](docs/architecture.md): the components derived from the specification, and each user story
  as a route through them.
- [docs/user-stories.md](docs/user-stories.md): personas and stories, from discovering a library to contributing one.
- [docs/failure-classes.md](docs/failure-classes.md): the four classes C1–C4, from first principles, and how
  groups, morphisms and the number ladder find them.
- [docs/scope.md](docs/scope.md): the refutation of the first scope, and the capabilities taken in.
- [docs/persistence.md](docs/persistence.md): profiles, required features, precedents.
- [docs/build-plan.md](docs/build-plan.md): build order by dependency, and the first proof of the system.
- [docs/spike-mutation.md](docs/spike-mutation.md): the first spike: flat cases against seeds and generators, on
  reintroduced bugs.
- [docs/generators.md](docs/generators.md): what a good generator is, refuting that we know; the deterministic suite
  and the free search.
- [docs/decisions.md](docs/decisions.md): decisions taken, with their reasons.
- [docs/prior-work.md](docs/prior-work.md): related work and what to adopt.

## Running

Lean (toolchain in `lean-toolchain`), no dependencies:

```sh
lake build
tools/fetch-gda.sh   # once: the decimal arithmetic testcases, pinned by checksum, into .cache/ (never committed)
./.lake/build/bin/generate profiles/exact.json out/exact.jsonl
tools/check.sh   # every profile generated twice, byte-identical; regressions and anchors append-only
```

The oracle (`QuantitySpec/Oracle.lean`) evaluates any case on values; the generator (`QuantitySpec/Generate.lean`)
expands the seeds, families, laws, limits and regressions of `spec/`, adds orbits by the strategies of
`spec/groups.json` and seeded samples, takes every expectation from the oracle, and stops if an orbit disagrees with
its seed or a law's sides disagree.
