# quantity-spec

How to derive conformant libraries of exact quantities (mathematics, physics, economics) from one correctly
engineered specification.

The libraries this serves exist in Lean 4 and TypeScript, with a shared conformance dataset (units-golden). This
repository consolidates the strategy settled on 2026-12-04: what the specification is, what is derived from it, and
in which order to build it.

## The strategy in one page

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
   closed). Designed (docs/persistence.md), not yet in the suites.
4. **The oracle** executes layers 1–3 and nothing else: Lean modules, the factors cited; its laws are checked by
   generation (every instance), not yet proven. It is
   neither a library nor a spike. No second oracle: the libraries are the independent versions (decisions.md, D5).
5. **Tests in layers**: seeds (expected outcomes from the oracle), generators for the passive groups (orbit cases need no
   oracle: same outcome as the seed; the other groups as laws, spec/laws.json), one property-testing interpreter per language, and a ratchet of frozen, shrunk
   counterexamples. Adequacy is to be measured by mutation score, starting with the historic bugs (one spike so far,
   [docs/spike-mutation.md](docs/spike-mutation.md)).
6. **Representations are free**: any encoding whose map to values is a morphism, whose fibres pass the generators,
   and whose costs meet the model. Users select operations, choices and observers, never groups: the groups are
   fixed by the physics, and a representation only trades cost.
7. **The specification exposes itself**, not only its tests: the structure, groups, operations, choices, data and
   any selected profile are canonical JSON, and the generators of the test data are part of it. The cases and
   regressions have JSON Schemas (`schema/`); the other spec files are held by the drift checks of [`tools/check.sh`](tools/check.sh).
   Anyone may write an interpreter, a generator or a library in any language against that JSON, without reading
   another library's code.
8. **An AI brief** (`AGENTS.md`, `llms.txt`) guides a developer from domain questions to a profile, the suite cut,
   a representation, the tests and persistence.

## Using the suites

A **suite** is a JSON Lines file: one case per line, each valid against
[schema/case.schema.json](schema/case.schema.json). Get it from a release (`<profile>.jsonl.gz`, built by
[`tools/release.sh`](tools/release.sh)) or generate it (below), and check its SHA-256 against [suites.lock](suites.lock): the same
specification version and profile give the same bytes.

A runner, in any language:

1. **Runs the suite of its profile**, cut by the profile's operations, every case: a capability supported in part is
   declared as a level (step 3), never by skipping cases ([docs/capabilities.md](docs/capabilities.md)). `features`
   say where a case comes from (`class:`, `boundary:`, `anchors`, and `capability:` on the captured tests, from the literature and from review), for
   reports.
2. **Evaluates** `op` on `args` (writings such as `1.5 km`, or the argument forms of the schema) with the case's
   parameters (`unit`, `scale`, `mode`, `n`, `ratios`, `parts`, `logic`, …), or runs `steps` on `model` for a
   `sequence`.
3. **Compares** with `expect`, exactly. A library that declares a level `L` (a profile's `levels` names them) may
   answer `levels[L]` instead; nothing else. The suite is the same whatever the levels: two profiles differing only in
   levels have one suite. `"malformed"` means the request must be rejected before any operation; `"value-or-out-of-range"` (a limit
   case) accepts `out-of-range`, or a value that is its `limit`: by equality where `limit` writes it (`far`: sign,
   numerator, denominator, power of ten, every integer a decimal text), by every probe where it is too large to write
   (`probes`, spec/probes.json: sign, order, leading digits, valuations at 2 and 5 and the unit parts there, lengths,
   residues modulo the case's two primes), computed from the library's own form without expanding it; a `roundTrip` with `refusable` may refuse. Cases sharing a `group` have one
   expected outcome; at a level each member gives the group's outcome there or that level's reason, its path
   crossing a value the level cannot hold (`(1 km ÷ 3) × 3` at `decimal-in-base`).
4. **Times** the cases carrying `cost`: per `family`, fits the growth exponent in `n` and checks it against
   `max(bound, read)` (+0.5).
5. **Reports** a failing case by its `about`; a case that breaks a library becomes a regression (AGENTS.md).

Outcome forms (values, points, complex values, levels, dates, texts, reasons, comparisons, booleans, shares and
sequences) are defined in the schema and in [docs/capabilities.md](docs/capabilities.md#outcome-formats).
[CHANGELOG.md](CHANGELOG.md) lists what changed between versions.

## Documents

- [docs/capabilities.md](docs/capabilities.md): every capability, by domain: its theory, literature, levels and tests
  (generated; checked current).
- [docs/sources.md](docs/sources.md): where the theory is taken from, ranked; [docs/next-specs.md](docs/next-specs.md):
  the capabilities to come.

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

Lean (toolchain in `lean-toolchain`); curl and unzip to fetch the decimal testcases the generator checks; Node for
cairn in tools/check.sh:

```sh
lake build
tools/fetch-gda.sh  # once: the decimal arithmetic testcases, pinned by checksum, into .cache/ (never committed)
./.lake/build/bin/generate profiles/exact.json out/exact.jsonl
tools/precheck.sh # minutes: the exact suite once, then every cheap check (schema, findings, capabilities, drift,
                  # links), every problem reported; --timing names the oracle's costliest operations and cases
tools/check.sh   # every profile generated twice (in parallel; CHECK_JOBS limits it), byte-identical, valid against the schema
                 # and as locked; the captured tests met; the capabilities page current, no drift; regressions
                 # append-only; a clean pass is recorded (out/passed.tree), and pre-push does not repeat it
                 # (both cap the oracle's memory, tools/watchdog.sh: a generator past SPEC_MEMORY_KB, 3 GB by
                 # default, is killed and the run fails naming it, out/memory.log)
tools/release.sh # the release assets: gzipped suites and their SHA-256, matching suites.lock
tools/install-hooks.sh # once per clone: pre-push runs cairn, then tools/check.sh (Node required)
```

The oracle ([`QuantitySpec/Oracle.lean`](QuantitySpec/Oracle.lean)) evaluates any case on values; the generator ([`QuantitySpec/Generate.lean`](QuantitySpec/Generate.lean))
expands the seeds, families, laws, limits and regressions of `spec/`, adds orbits by the strategies of
[`spec/groups.json`](spec/groups.json) and seeded samples, takes every expectation from the oracle, and stops if an orbit disagrees with
its seed or a law's sides disagree.

## Licence

Apache License 2.0 ([LICENSE](LICENSE)): the specification, schemas, suites, tools and documents. The General Decimal
Arithmetic testcases are not part of this repository: [`tools/fetch-gda.sh`](tools/fetch-gda.sh) fetches them, under their own terms.

<!-- reviewed at spec 0.10.0, content 7a5dbd3c29d32075 -->
