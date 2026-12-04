# Capabilities

Generated from `spec/capabilities.json`; edit that file. The specification organised by capability: each a sound structure of mathematics or physics, defined in full by its theory and anchored in its literature. The oracle implements every capability in full: it sticks to the theory. An implementation supports a capability in full or at a named level, a declared partial support (an alternative outcome accepted where the level cannot give the theory's); a level never changes the specification. Choices remain only where the theory itself leaves a decision with different values.

## Mathematics

| Capability | Theory | Literature | Levels | Oracle | Anchors | Tests (pending) |
| --- | --- | --- | --- | --- | --- | --- |
| `rational-arithmetic` | quantities form a vector space over the rationals graded by the dimension group: sums within a grade, products and quotients across grades, integer powers (0^0 = 1, the empty product), a total order within a grade, the empty sum the zero of its grade | [wikipedia-division-by-zero](https://en.wikipedia.org/wiki/Division_by_zero); [wikipedia-repeating-decimal](https://en.wikipedia.org/wiki/Repeating_decimal); [gda-dectest](https://speleotrove.com/decimal/dectest.zip); [zero-power](https://en.wikipedia.org/wiki/Zero_to_the_power_of_zero); [empty-sum](https://en.wikipedia.org/wiki/Empty_sum) | `decimal-amounts`; `decimal-in-base`; `bounded-range` | implemented | 14 | 20 (0) |
| `rounding` | rounding to a multiple of a positive quantum by a named mode: the directed modes, and the half modes differing only at ties; translation by quanta a symmetry (by even multiples for half-even and half-odd), reflection exchanging the mirrored modes | [java-roundingmode](https://docs.oracle.com/en/java/javase/21/docs/api/java.base/java/math/RoundingMode.html); [gda-dectest](https://speleotrove.com/decimal/dectest.zip) |  | implemented | 70 | 5 (0) |
| `apportionment` | allocation of whole quanta proportionally by the largest remainder (Hamilton) method: conservation, the quota rule, the Alabama and population paradoxes it admits (Balinski-Young) | [wikipedia-largest-remainder](https://en.wikipedia.org/wiki/Largest_remainder_method); [wikipedia-apportionment-paradox](https://en.wikipedia.org/wiki/Apportionment_paradox); [wikipedia-quota-rule](https://en.wikipedia.org/wiki/Quota_rule); [ruby-money-allocate](https://github.com/RubyMoney/money/blob/main/lib/money/money.rb) |  | implemented | 9 | 8 (0) |
| `symbolic-factors` | values and factors in the field Q(π): exact, equality decided on the canonical form (π is transcendental), order decided by refining rational bounds of π; approximation only on demand, at a stated precision and mode (Richardson's theorem bars wider classes) | [nist-sp811-ch5](https://www.nist.gov/pml/special-publication-811/nist-guide-si-chapter-5-units-outside-si); [nist-sp811-b8-degree](https://www.nist.gov/pml/special-publication-811/nist-guide-si-appendix-b-conversion-factors/nist-guide-si-appendix-b8) | `rational-only` | pending | 0 | 12 (12) |
| `rational-exponents` | dimensions graded by Q^B; a rational power of a quantity whose value has that root in Q, else irrational (exact in the algebraic numbers, a further capability) | [wikipedia-noise-spectral-density](https://en.wikipedia.org/wiki/Noise_spectral_density) | `integer-exponents` | pending | 0 | 4 (4) |

## Physics

| Capability | Theory | Literature | Levels | Oracle | Anchors | Tests (pending) |
| --- | --- | --- | --- | --- | --- | --- |
| `dimensional-analysis` | dimensions form a free abelian group on the base quantities; only quantities of one dimension are added, subtracted or compared; dimension one for ratios, with rad and sr special names for the number one | [wikipedia-dimensional-analysis](https://en.wikipedia.org/wiki/Dimensional_analysis); [nist-sp811-ch4](https://www.nist.gov/pml/special-publication-811/nist-guide-si-chapter-4-two-classes-si-units-and-si-prefixes) |  | implemented | 4 |  |
| `units` | a unit is a dimension and an exact positive factor; a change of unit acts on values as a group, and every operation is equivariant under it | [nist-sp811-b8](https://www.nist.gov/pml/special-publication-811/nist-guide-si-appendix-b-conversion-factors/nist-guide-si-appendix-b8) |  | implemented | 15 | 2 (0) |
| `kinds` | quantities of one dimension may be of different kinds (frequency and activity, absorbed dose and dose equivalent, luminous flux and intensity): only quantities of one kind are added or compared | [nist-sp811-ch4](https://www.nist.gov/pml/special-publication-811/nist-guide-si-chapter-4-two-classes-si-units-and-si-prefixes) | `dimensions-only` | implemented | 0 | 3 (0) |
| `affine-points` | points of an affine space over a quantity: point - point is a difference, point + difference a point, points are not added; Celsius temperature t = T - 273.15 K, a Celsius difference the same in K | [wikipedia-affine-space](https://en.wikipedia.org/wiki/Affine_space); [nist-sp811-ch4](https://www.nist.gov/pml/special-publication-811/nist-guide-si-chapter-4-two-classes-si-units-and-si-prefixes) | `linear-only` | implemented | 0 | 3 (0) |
| `logarithmic-units` | a level is a point referred to a stated reference, a gain in dB, B or Np a difference: level + gain = level, level - level = gain, level + level refused; levels of incoherent powers combine as 10 lg(Σ 10^(L/10)); exact where the ratio is a power of ten, else irrational, approximated on demand | [nist-sp811-ch5](https://www.nist.gov/pml/special-publication-811/nist-guide-si-chapter-5-units-outside-si); [wikipedia-decibel](https://en.wikipedia.org/wiki/Decibel) | `linear-only` | pending | 0 | 10 (10) |
| `currencies-and-calendars` | currencies are base dimensions, converted by multiplying by a dated rate (a quantity target/source), rounded to the minor unit when asked; dates are points of an affine time line in the proleptic Gregorian calendar, days durations, months and years calendar units added with the day clamped | [wikipedia-iso-4217](https://en.wikipedia.org/wiki/ISO_4217); [wikipedia-leap-year](https://en.wikipedia.org/wiki/Leap_year); [java-localdate-plusmonths](https://docs.oracle.com/en/java/javase/21/docs/api/java.base/java/time/LocalDate.html); [wikipedia-iso-8601](https://en.wikipedia.org/wiki/ISO_8601); [wikipedia-affine-space](https://en.wikipedia.org/wiki/Affine_space) | `no-calendar` | pending | 0 | 11 (11) |
| `presentation` | metrological practice for writing a value: the value is independent of the unit written (A = {A}[A]); a writing policy chooses the unit (as given or the left operand, base units, compact prefixes for numerical values in [0.1, 1000) by steps of 10^3, one unit for a set of values), keeps the value, is idempotent, and compact depends on the value only; digits written imply no significance (values, not measurements) | [nist-sp811-ch7](https://www.nist.gov/pml/special-publication-811/nist-guide-si-chapter-7-rules-and-style-conventions-expressing-values); [pint-overview](https://pint.readthedocs.io/en/stable/getting/overview.html) |  | pending | 0 | 6 (6) |

## Outcome formats

- **value**: {dimension, value}: value an integer or a reduced fraction; in Q(π), the terms c·π^k by decreasing k joined by ' + ' or ' - ' (1/180·π + 1), a rational function as (numerator)/(denominator) with the denominator's leading coefficient 1
- **point**: {dimension, point: true, value}: a point's coordinate in its base unit
- **level**: {level, unit}: a level referred to the unit's reference (33 dBm), the level an exact rational
- **date**: {date}: an ISO 8601 calendar date
- **text**: {text}: a writing produced by a writing policy
- **reasons**: refused, out-of-domain, division-by-zero, non-terminating, irrational, out-of-range, unsupported

Anchors from `gda-dectest` are fetched (tools/fetch-gda.sh) and counted at generation, not here.

## Outside the theory

- **measurement**: quantities are exact values, not measurement results: digits imply no resolution or uncertainty (the GUM is a future capability)
- **engineering**: codecs, representations, cost and range are engineering, specified as laws and levels, not as a capability of the theory
