# Capabilities

Generated from `spec/capabilities.json`; edit that file. The specification organised by capability: each a sound structure of mathematics or physics, defined in full by its theory and anchored in its literature. The oracle implements every capability in full: it sticks to the theory. An implementation supports a capability in full or at a named level, a declared partial support (an alternative outcome accepted where the level cannot give the theory's); a level never changes the specification. Choices remain only where the theory itself leaves a decision with different values.

## Mathematics

| Capability | Theory | Literature | Levels | Oracle | Anchors | Tests (pending) |
| --- | --- | --- | --- | --- | --- | --- |
| `normalisation` | the value map: every writing of a quantity (digits, trailing zeros, exponents, fractions, signs, zero, prefixed, compound and powered symbols, π) read to its value, A = {A}[A], and the value given in one canonical form (a reduced fraction or the canonical text of ℚ(π), the dimension's base symbols sorted); tested alone by the operation `normalise`, and inside every operation by the orbits | [nist-sp811-ch7](https://www.nist.gov/pml/special-publication-811/nist-guide-si-chapter-7-rules-and-style-conventions-expressing-values) |  | implemented | 0 | 2 (0) |
| `rational-arithmetic` | quantities form a vector space over the rationals graded by the dimension group: sums within a grade, products and quotients across grades, integer powers (0^0 = 1, the empty product), a total order within a grade, the empty sum the zero of its grade | [wikipedia-division-by-zero](https://en.wikipedia.org/wiki/Division_by_zero); [wikipedia-repeating-decimal](https://en.wikipedia.org/wiki/Repeating_decimal); [gda-dectest](https://speleotrove.com/decimal/dectest.zip); [zero-power](https://en.wikipedia.org/wiki/Zero_to_the_power_of_zero); [empty-sum](https://en.wikipedia.org/wiki/Empty_sum) | `decimal-amounts`; `decimal-in-base`; `bounded-range` | implemented | 14 | 21 (0) |
| `rounding` | rounding to a multiple of a positive quantum by a named mode: the directed modes, and the half modes differing only at ties; translation by quanta a symmetry (by even multiples for half-even and half-odd), reflection exchanging the mirrored modes | [java-roundingmode](https://docs.oracle.com/en/java/javase/21/docs/api/java.base/java/math/RoundingMode.html); [gda-dectest](https://speleotrove.com/decimal/dectest.zip) |  | implemented | 70 | 5 (0) |
| `apportionment` | allocation of whole quanta proportionally by the largest remainder (Hamilton) method: conservation, the quota rule, the Alabama and population paradoxes it admits (Balinski-Young) | [wikipedia-largest-remainder](https://en.wikipedia.org/wiki/Largest_remainder_method); [wikipedia-apportionment-paradox](https://en.wikipedia.org/wiki/Apportionment_paradox); [wikipedia-quota-rule](https://en.wikipedia.org/wiki/Quota_rule); [ruby-money-allocate](https://github.com/RubyMoney/money/blob/main/lib/money/money.rb) |  | implemented | 9 | 8 (0) |
| `symbolic-factors` | values and factors in the field Q(π): exact, equality decided on the canonical form (π is transcendental), order decided by refining rational bounds of π; approximation only on demand, at a stated precision and mode (Richardson's theorem bars wider classes) | [nist-sp811-ch5](https://www.nist.gov/pml/special-publication-811/nist-guide-si-chapter-5-units-outside-si); [nist-sp811-b8-degree](https://www.nist.gov/pml/special-publication-811/nist-guide-si-appendix-b-conversion-factors/nist-guide-si-appendix-b8) | `rational-only` | implemented | 0 | 12 (0) |
| `rational-exponents` | dimensions graded by Q^B; a rational power of a quantity whose value has that root in Q, else irrational (exact in the algebraic numbers, a further capability) | [wikipedia-noise-spectral-density](https://en.wikipedia.org/wiki/Noise_spectral_density) | `integer-exponents` | implemented | 0 | 4 (0) |

## Physics

| Capability | Theory | Literature | Levels | Oracle | Anchors | Tests (pending) |
| --- | --- | --- | --- | --- | --- | --- |
| `dimensional-analysis` | dimensions form a free abelian group on the base quantities; only quantities of one dimension are added, subtracted or compared; dimension one for ratios, with rad and sr special names for the number one | [wikipedia-dimensional-analysis](https://en.wikipedia.org/wiki/Dimensional_analysis); [nist-sp811-ch4](https://www.nist.gov/pml/special-publication-811/nist-guide-si-chapter-4-two-classes-si-units-and-si-prefixes) |  | implemented | 4 |  |
| `units` | a unit is a dimension and an exact positive factor; a change of unit acts on values as a group, and every operation is equivariant under it | [nist-sp811-b8](https://www.nist.gov/pml/special-publication-811/nist-guide-si-appendix-b-conversion-factors/nist-guide-si-appendix-b8) |  | implemented | 15 | 2 (0) |
| `kinds` | quantities of one dimension may be of different kinds (frequency and activity, absorbed dose and dose equivalent, luminous flux and intensity): only quantities of one kind are added or compared; kinds from units are partial (J/K is heat capacity and entropy), a kind the unit does not name is not checked, and a coherent unit names none | [nist-sp811-ch4](https://www.nist.gov/pml/special-publication-811/nist-guide-si-chapter-4-two-classes-si-units-and-si-prefixes) | `dimensions-only` | implemented | 0 | 9 (0) |
| `affine-points` | points of an affine space over a quantity: point - point is a difference, point + difference a point, points are not added; Celsius temperature t = T - 273.15 K, a Celsius difference the same in K | [wikipedia-affine-space](https://en.wikipedia.org/wiki/Affine_space); [nist-sp811-ch4](https://www.nist.gov/pml/special-publication-811/nist-guide-si-chapter-4-two-classes-si-units-and-si-prefixes) | `linear-only` | implemented | 0 | 3 (0) |
| `logarithmic-units` | a level is a point referred to a stated reference, a gain in dB, B or Np a difference: level + gain = level, level - level = gain, level + level refused; levels of incoherent powers combine as 10 lg(Σ 10^(L/10)); exact where the ratio is a power of ten, else irrational, approximated on demand | [nist-sp811-ch5](https://www.nist.gov/pml/special-publication-811/nist-guide-si-chapter-5-units-outside-si); [wikipedia-decibel](https://en.wikipedia.org/wiki/Decibel) | `linear-only` | implemented | 0 | 12 (0) |
| `currencies-and-calendars` | currencies are base dimensions, converted by multiplying by a dated rate (a quantity target/source), rounded to the minor unit when asked; dates are points of an affine time line in the proleptic Gregorian calendar, days durations, months and years calendar units added with the day clamped | [iso-4217-list-one](https://www.six-group.com/dam/download/financial-information/data-center/iso-currrency/lists/list-one.xml); [wikipedia-iso-4217](https://en.wikipedia.org/wiki/ISO_4217); [wikipedia-leap-year](https://en.wikipedia.org/wiki/Leap_year); [java-localdate-plusmonths](https://docs.oracle.com/en/java/javase/21/docs/api/java.base/java/time/LocalDate.html); [wikipedia-iso-8601](https://en.wikipedia.org/wiki/ISO_8601); [wikipedia-affine-space](https://en.wikipedia.org/wiki/Affine_space) | `no-calendar` | implemented | 0 | 11 (0) |
| `presentation` | metrological practice for writing a value: the value is independent of the unit written (A = {A}[A]); a writing policy chooses the unit (as given or the left operand, base units, compact prefixes for numerical values in [1, 1000) (within NIST's recommended 0.1 to 1000, the one choice that makes the writing unique) by steps of 10^3, one unit for a set of values), keeps the value, is idempotent, and compact depends on the value only; digits written imply no significance (values, not measurements) | [nist-sp811-ch7](https://www.nist.gov/pml/special-publication-811/nist-guide-si-chapter-7-rules-and-style-conventions-expressing-values); [pint-overview](https://pint.readthedocs.io/en/stable/getting/overview.html) |  | implemented | 0 | 6 (0) |

## Outcome formats

- **value**: {dimension, value}: value an integer or a reduced fraction; in Q(π), the terms c·π^k by decreasing k joined by ' + ' or ' - ' (1/180·π + 1), a rational function as (numerator)/(denominator) with the denominator's leading coefficient 1
- **point**: {dimension, point: true, value}: a point's coordinate in its base unit
- **level**: {level, unit}: a level referred to the unit's reference (33 dBm), the level an exact rational
- **date**: {date}: an ISO 8601 calendar date
- **text**: {text}: a writing produced by a writing policy
- **reasons**: refused, out-of-domain, division-by-zero, non-terminating, irrational, out-of-range, unsupported
- **malformed**: the request is rejected before any operation: a mode, unit, amount or parameter outside the specification, never read as a default

## Generation classes

From `spec/findings/generation.json`: what each class varies, what generates it, its captured tests, and its cases in the exact suite.

| Class | Varies | Generator | Tests | Cases |
| --- | --- | --- | --- | --- |
| `reason-pairs` | every pair of reasons an operation can give, both made to apply at once (a dimension mismatch with a zero divisor, a zero parameter with a fractional size): the outcome is the first in the order | families reason-pairs, reason-pairs-rounded | 5 | 614 |
| `zero-parameters` | each operation's parameters at zero and empty (quanta, ratios, parts, modes) | families zero-parameters, zero-parameters-split | 4 | 320 |
| `malformed-input` | each parameter misspelled, missing, of the wrong type | families malformed-modes, malformed-units, malformed-amounts | 2 | 23 |
| `non-decimal-quotients` | quotients, ratios and conversions whose exact value has a prime factor coprime to 10 in its denominator (the coprime class of split), under every level | families denominator-classes, denominator-classes-converted | 6 | 515 |
| `rounding-ties` | values exactly on a half quantum, at even and odd neighbours, both signs, under every mode | families rounding-branches | 3 | 2917 |
| `rounding-symmetries` | the rounding laws by mode: translation by one and two quanta, reflection, idempotence (spec/laws.json) | spec/laws.json (rounding laws by mode) | 1 | 1 |
| `allocation-ties` | allocations whose remainders tie, ratios permuted, and the apportionment paradoxes (Alabama, quota rule) | anchors (Alabama, Hare quota, RubyMoney) | 4 | 4 |
| `powers-at-zero` | zero to every exponent, and expressions where a zero factor meets an inverse | families powers-at-zero | 2 | 332 |
| `range` | magnitudes at and beyond the range every implementation holds exactly (spec/seeds/boundaries.json) | spec/seeds/boundaries.json and the limits | 2 | 2 |
| `degenerate-sums` | sums of nothing, of zeros of different dimensions, with and without a unit | families degenerate-sums | 3 | 7 |
| `laws-at-zero` | each law instantiated at a zero, a tie and a value crossing zero (spec/laws.json) | spec/laws.json (zero, tie and crossing instances) | 1 | 1 |
| `kind-pairs` | every pair of symbols sharing a dimension but not a kind, under every same-kind operation | families kind-pairs, kind-pairs-compared | 9 | 1192 |
| `affine-combinations` | point and difference in every position of every operation (point+difference, point-point, point+point, difference-point) | families affine-sum, affine-subtract, affine-compare, affine-min, affine-multiply | 3 | 319 |
| `notation-not-precision` | the same value written with trailing zeros and other digit counts | families notation-not-precision | 3 | 327 |
| `symbolic-equality` | values of ℚ(π) equal by different writings (degrees, radians, fractions of π) | families symbolic-equality | 3 | 28 |
| `symbolic-order` | values of ℚ(π) compared with rationals ever closer to them (convergents of 180/π) | families symbolic-order | 3 | 13 |
| `symbolic-arithmetic` | sums, quotients and rational functions in π; cancellations of π | families symbolic-arithmetic-sum, symbolic-arithmetic-subtract, symbolic-arithmetic-divide, symbolic-arithmetic-multiply | 5 | 276 |
| `symbolic-rounding` | values of ℚ(π) rounded at growing scales | families symbolic-rounding | 1 | 232 |
| `rational-roots` | rational powers of perfect powers, of non-powers (irrational), of negatives with even roots, with rational dimensions | families rational-roots | 4 | 418 |
| `level-exactness` | levels of ratios that are powers of ten (exact) and not (irrational), power and root-power | families level-exactness | 3 | 45 |
| `level-algebra` | level and gain in every position of sum, subtract and convert; references changed | families level-algebra, level-algebra-subtract | 4 | 54 |
| `level-combination` | incoherent sums, differences and means of levels, rounded at growing scales | families level-combination | 5 | 41 |
| `currency-dimensions` | currencies mixed in every operation; rates as quantities | families currency-dimensions | 2 | 232 |
| `minor-units` | every ISO 4217 minor unit (0, 2, 3, 4) under every mode, ties included | families minor-units | 2 | 1542 |
| `calendar-month-ends` | the last days of every month plus months, across leap and common years | families calendar-month-ends | 2 | 56 |
| `calendar-leap-years` | the end of February in years divisible by 4, 100 and 400 | families calendar-leap-years | 2 | 11 |
| `calendar-points` | dates as points: date-date, date+duration, date+date, months against durations | families calendar-points-sum, calendar-points-subtract, calendar-points-compare | 3 | 195 |
| `writing-compact` | values across every prefix boundary, given in every prefixed unit (the writing depends on the value only) | families writing-compact | 5 | 738 |
| `writing-as-given` | results written in an operand's unit, decimal and not | families writing-as-given | 1 | 10 |
| `normalisation` | every class of writing of a value read alone (digits, exponents, fractions, signs and zero, prefixed and compound symbols, powers, π): the value map tested apart from every operation, so a broken reader is diagnosed once | families normalisation, normalisation-symbolic | 2 | 2120 |

Anchors from `gda-dectest` are fetched (tools/fetch-gda.sh) and counted at generation, not here.

## Outside the theory

- **measurement**: quantities are exact values, not measurement results: digits imply no resolution or uncertainty (the GUM is a future capability)
- **engineering**: codecs, representations, cost and range are engineering, specified as laws and levels, not as a capability of the theory
