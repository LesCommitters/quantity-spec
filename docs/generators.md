# What makes a good generator: refuting that we know

A refutation of 2026-12-04; the next steps below carry their status at the current version (spec/version.json).

Claim tested: "the generator we have is deterministic and good at finding issues." Refuted. It is a reproducible
random sampler over writings. What it lacks, by the spike's evidence and the testing literature:

1. **It varies writings, never values.** Orbits re-express a fixed seed, so they find C1 only. C2 and C3 live in value
   space, at boundaries no seed covers: both mutants that survived the spike (zero at an extreme exponent; a
   conversion from a unit whose factor has a numerator other than one) were seed gaps.
2. **It samples uniformly where faults are not uniform.** Exponents −2..2 on five generators never reach 10^±10^6, a
   denominator of 3^40, or the boundary where an implementation changes representation (a JavaScript `number`
   becoming a `bigint`). Hypothesis and fast-check bias toward edges (0, ±1, extremes, powers of two) on purpose.
   The live bug found was reached through a hand-written limit seed, not by the generator.
3. **It has no coverage criterion.** Interaction studies (Kuhn et al., NIST) find most faults triggered by
   interactions of 2 to 6 factors; a t-way covering array guarantees every pair (or triple) of factor values with few
   cases. Our factors: operation, argument position, generator class (ten, twos and fives, coprime), sign, magnitude
   class, representation boundary. The strategies we have are ad hoc and guarantee nothing.
4. **It does not shrink.** A failing orbit is reported as found, not reduced to the smallest seed and group element,
   so regressions would be noisy.
5. **It has no feedback.** Coverage-guided fuzzing (AFL, libFuzzer) and targeted property-based testing steer toward
   inputs reaching new code or new outcomes; ours never learns from what it found.
6. **Its adequacy measure is weak.** Nine mutants, six historic, cannot rank generators. Mutants must be generated
   systematically (operator replacement, off-by-one, swapped branches, dropped normalisation) and scored per class.

## The design that follows

Two parts with different duties:

- **The suite: deterministic, committed, growing.**
  - *Boundary classes from the mathematics*, for values and for writings: zero, ±1, the sign, decimals and their
    trailing zeros, every class of denominator (1, 2^a, 5^b, 2^a·5^b, coprime to 10, mixed), magnitudes near and
    past every stated bound, factors with numerators and denominators other than one, ties of every rounding mode.
  - *Covering arrays* over the factors (t = 2 first, then 3), so each interaction is covered by construction.
  - *Edge-biased seeded samples* for what remains, from splitmix64 seeded by the profile.
  - *Every regression*, append-only (AGENTS.md).
- **The search: free, offline, against the libraries.** Random, coverage-guided or mutation-guided; anything that
  finds a failure is shrunk (smallest value, smallest group element) and frozen into the regressions. The suite stays
  deterministic and only grows; the search may change at will.

"Good" is then measurable: mutation score per class (C1–C4) at a fixed case budget, generator against generator,
with systematically generated mutants and the historic ones.

## The generator depends on the configuration, as a union crossed

Refuted: "a good generator does not depend on the chosen groups and representation". Expected outcomes never depend
on the representation (they are the oracle's, on values), but where faults are does: an amount with a unit factor
breaks on factors with numerators other than one (the mutant the spike missed); JavaScript digits break around 2^53
where a `number` becomes a `bigint`; a coefficient and exponent breaks on far exponents and zero at extremes; a
reduced fraction on large coprime parts; a fixed quantum at one quantum from a whole.

So the suite for a configuration is a **union of components, each selected by the configuration**: the profile's
operations, levels and capabilities (seeds, families, laws, limits, expectations); the groups of the public writings;
and the boundary families of each representation the profile names ([`spec/representations.json`](../spec/representations.json)). A union alone is
not enough, since faults arise where components meet (a change of unit on a value at 2^53): every component's seeds
go through every orbit strategy, so components are crossed, not only joined. Covering arrays will make the crossing
systematic.

Two guarantees keep this fair: a representation adds cases but never changes an expectation, and adding a
representation to the catalogue changes no other profile's suite (the `exact` and `decimal-in-base` suites kept their
bytes when the catalogue was added).

## Next steps
1. ~~Value generators by boundary class~~: done, [`spec/seeds/boundaries.json`](../spec/seeds/boundaries.json) (classes × operation templates, then orbits).
2. A covering-array strategy over the factors in [`spec/groups.json`](../spec/groups.json): not yet.
3. Edge bias in the sampled strategy: not yet.
4. A shrinker for failing orbits; the regression format already records seed and class: not yet.
5. A mutant generator for the TypeScript and Lean libraries, and the score as the measure: not yet (one spike,
   [docs/spike-mutation.md](spike-mutation.md)).

Items 2 to 5 are tracked in [suite-plan.md](suite-plan.md), with coverage as the measure rather than mutation.

Added since: families by class (spec/seeds/families.json), laws with conditions (spec/laws.json), and model-based
sequences for the state machines (spec/seeds/sequences.json).

<!-- reviewed at spec 0.11.1, content 3e9603f61618454d -->
