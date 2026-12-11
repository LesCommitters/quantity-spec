# The strategy

What the specification is, what is derived from it, and in which order, as settled on 2026-12-04 and kept since.
The decisions that refined it are in [decisions.md](decisions.md).

1. **The specification, top-down.** Each layer constrains only those below it.
   1. *Value structure* (mathematics): quantities form a field graded by the dimension group (ℤ^B; ℚ^B with rational
      exponents, a capability whose absence is the level `integer-exponents`), with kinds of quantity as a finer grading, affine spaces for points (temperatures, times, dates), and
      a number ladder (decimal, rational, symbolic), symbols approximated only on demand, to a stated precision.
   2. *Symmetry groups* (physics), in the mathematical sense: G₁ change of unit, (ℚ>0)^B acting by the character
      λ^d; G₂ change of origin, on points; G₃ permutations of symmetric operations; and each operation's own
      symmetries (sign reflection (the mirrored mode: floor and ceil, half-floor and half-ceil exchange; the others are their own mirror), translation by whole quanta (floor, ceil, half-floor, half-ceil; half-even and half-odd by an even number of quanta only; the sign-defined modes to-zero, from-zero, half-to-zero, half-from-zero by none), scaling and permutation of allocation ratios).
   3. *Operations* as equivariant morphisms of the structure, with their laws and an order of precedence for refusal
      reasons.
   4. *Choices*: only where layers 1–3 leave a decision; each alternative well defined on values, each with its
      trade-off.
   5. *Data*: vocabularies with cited factors (BIPM, NIST), currency rates with dates, calendars; versioned.
   6. *Cost model*: bounds in the size of the writing (digits in and out), from complexity theory (D19).
2. **A profile is what everything selects**: the operations, the levels declared (partial support of a capability,
   or the alternative of a choice point), the representations, and the specification version, under a versioned URI. The test suite is cut from the specification by the profile, mechanically.
3. **Persistence**: a stored value (or an envelope) carries its `profile` and `requires: [features]`, each feature
   `compat`, `ro_compat` or `incompat`; a reader hydrates only what its profile covers and refuses the rest (fail
   closed). Designed (persistence.md), not yet in the suites.
4. **The oracle** executes layers 1–3 and nothing else: Lean modules, the factors cited; its laws are checked by
   generation (every instance), not yet proven. It is
   neither a library nor a spike. No second oracle: the libraries are the independent versions (decisions.md, D5).
5. **Tests in layers**: seeds (expected outcomes from the oracle), generators for the passive groups (orbit cases need no
   oracle: same outcome as the seed; the other groups as laws, spec/laws.json), one property-testing interpreter per language, and a ratchet of frozen, shrunk
   counterexamples. Adequacy is to be measured by mutation score, starting with the historic bugs (one spike so far,
   [spike-mutation.md](spike-mutation.md)).
6. **Representations are free**: any encoding whose map to values is a morphism, whose fibres pass the generators,
   and whose costs meet the model. Users select operations, choices and observers, never groups: the groups are
   fixed by the physics, and a representation only trades cost.
7. **The specification exposes itself**, not only its tests: the structure, groups, operations, choices, data and
   any selected profile are canonical JSON, and the generators of the test data are part of it. The cases and
   regressions have JSON Schemas (`schema/`); the other spec files are held by the drift checks of [`tools/check.sh`](../tools/check.sh).
   Anyone may write an interpreter, a generator or a library in any language against that JSON, without reading
   another library's code.
8. **An AI brief** (`AGENTS.md`, `llms.txt`) guides a developer from domain questions to a profile, the suite cut,
   a representation, the tests and persistence.

<!-- reviewed at spec 0.10.0, content c3deba1523cdb626 -->
