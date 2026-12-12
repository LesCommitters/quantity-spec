# Scope

The first scope (ℚ graded by ℤ^B, three global groups, operations only) was refuted on 2026-12-04. What was taken
in is below, as it stands at the current version (spec/version.json); the full list of capabilities, with their theory, levels and tests, is
[docs/capabilities.md](capabilities.md), and what is to come [docs/next-specs.md](next-specs.md).

## Mathematics
- **Kinds of quantity**: torque and energy, Hz and Bq, rad and a count share a dimension; the VIM (1.2) tells them
  apart. A finer grading: the capability `kinds`, a library may declare the level `dimensions-only`.
- **Fractional exponents**: V/√Hz; dimensions in ℚ^B (the capability `rational-exponents`, the level
  `integer-exponents` for ℤ^B); a root rational or `irrational`.
- **Irrational and symbolic factors**: a degree is π/180 rad. Symbols in a class with decidable equality: ℚ(π) now
  (`symbolic-factors`), algebraic numbers to come; approximation on demand, to a stated precision and mode.
- **Logarithmic units**: dB, B, Np, maps through a logarithm (pH not yet).
- **Currencies**: separate base dimensions; conversion by a rate with a date, as data, never a group element.
- **Calendars and points**: dates and times as affine points; months as calendar units (a year twelve of them), not fixed
  multiples of a second.
- **Per-operation groups**: sign reflection (the mirrored mode: floor and ceil, half-floor and half-ceil exchange; the others are their own mirror), translation by whole quanta (floor, ceil, half-floor, half-ceil; half-even and half-odd by an even number of quanta only; the sign-defined modes to-zero, from-zero, half-to-zero, half-from-zero by none), scaling and permutation of allocation ratios (ties to the first
  part, a rule).
- **Precedence of refusal reasons** when several apply.
- Added since: products, complex quantities, statistics, defining constants; and, in computer science, cost, state
  machines and logic.

## Engineering
- **Codecs and vocabularies** as representations too: text has its own π and groups (notation, spacing, symbols) and
  its laws (`decode ∘ encode` the identity on values, `encode ∘ decode` idempotent); merging vocabularies
  commutative and associative.
- **Equality, hashing and order** as observers: hash a function of the value, order agreeing with equality.
- **Types against values**: static dimension types refuse exactly what values refuse.
- **Ground truth**: factors cited from BIPM and NIST.
- **Cost** in the specification, bounded in the size of the writing (now the capability `cost`, D19); range limits
  stated on values, never on writings.
- **Versions**: specification, vocabulary, profile.
- **Adequacy**: mutation score and generator coverage.

<!-- reviewed at spec 0.11.1, content a3809568a19542d8 -->
