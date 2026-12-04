# Capabilities

Generated from `spec/capabilities.json`; edit that file. The specification organised by capability: each a sound structure of mathematics or physics, defined in full by its theory and anchored in its literature. The oracle implements every capability in full: it sticks to the theory. An implementation supports a capability in full or at a named level, a declared partial support (an alternative outcome accepted where the level cannot give the theory's); a level never changes the specification. Choices remain only where the theory itself leaves a decision with different values.

## Mathematics

| Capability | Theory | Literature | Levels | Oracle | Anchors | Tests pending |
| --- | --- | --- | --- | --- | --- | --- |
| `rational-arithmetic` | quantities form a vector space over the rationals graded by the dimension group: sums within a grade, products and quotients across grades, integer powers (0^0 = 1, the empty product), a total order within a grade, the empty sum the zero of its grade | [wikipedia-division-by-zero](https://en.wikipedia.org/wiki/Division_by_zero); [wikipedia-repeating-decimal](https://en.wikipedia.org/wiki/Repeating_decimal); [gda-dectest](https://speleotrove.com/decimal/dectest.zip); [zero-power](https://en.wikipedia.org/wiki/Zero_to_the_power_of_zero); [empty-sum](https://en.wikipedia.org/wiki/Empty_sum) | `decimal-amounts`; `decimal-in-base`; `bounded-range` | implemented | 14 | 20 |
| `rounding` | rounding to a multiple of a positive quantum by a named mode: the directed modes, and the half modes differing only at ties; translation by quanta a symmetry (by even multiples for half-even and half-odd), reflection exchanging the mirrored modes | [java-roundingmode](https://docs.oracle.com/en/java/javase/21/docs/api/java.base/java/math/RoundingMode.html); [gda-dectest](https://speleotrove.com/decimal/dectest.zip) |  | implemented | 70 | 5 |
| `apportionment` | allocation of whole quanta proportionally by the largest remainder (Hamilton) method: conservation, the quota rule, the Alabama and population paradoxes it admits (Balinski-Young) | [wikipedia-largest-remainder](https://en.wikipedia.org/wiki/Largest_remainder_method); [wikipedia-apportionment-paradox](https://en.wikipedia.org/wiki/Apportionment_paradox); [wikipedia-quota-rule](https://en.wikipedia.org/wiki/Quota_rule); [ruby-money-allocate](https://github.com/RubyMoney/money/blob/main/lib/money/money.rb) |  | implemented | 9 | 8 |
| `symbolic-factors` | factors in a class with decidable equality (Q(pi), algebraic numbers), approximation on demand |  |  | planned |  |  |
| `rational-exponents` | dimensions graded by Q^B, roots typed |  |  | planned |  |  |

## Physics

| Capability | Theory | Literature | Levels | Oracle | Anchors | Tests pending |
| --- | --- | --- | --- | --- | --- | --- |
| `dimensional-analysis` | dimensions form a free abelian group on the base quantities; only quantities of one dimension are added, subtracted or compared; dimension one for ratios, with rad and sr special names for the number one | [wikipedia-dimensional-analysis](https://en.wikipedia.org/wiki/Dimensional_analysis); [nist-sp811-ch4](https://www.nist.gov/pml/special-publication-811/nist-guide-si-chapter-4-two-classes-si-units-and-si-prefixes) |  | implemented | 4 |  |
| `units` | a unit is a dimension and an exact positive factor; a change of unit acts on values as a group, and every operation is equivariant under it | [nist-sp811-b8](https://www.nist.gov/pml/special-publication-811/nist-guide-si-appendix-b-conversion-factors/nist-guide-si-appendix-b8) |  | implemented | 15 | 2 |
| `kinds` | quantities of one dimension may be of different kinds (frequency and activity, absorbed dose and dose equivalent, luminous flux and intensity): only quantities of one kind are added or compared | [nist-sp811-ch4](https://www.nist.gov/pml/special-publication-811/nist-guide-si-chapter-4-two-classes-si-units-and-si-prefixes) | `dimensions-only` | pending | 0 | 3 |
| `affine-points` | points of an affine space over a quantity: point - point is a difference, point + difference a point, points are not added; Celsius temperature t = T - 273.15 K, a Celsius difference the same in K | [wikipedia-affine-space](https://en.wikipedia.org/wiki/Affine_space); [nist-sp811-ch4](https://www.nist.gov/pml/special-publication-811/nist-guide-si-chapter-4-two-classes-si-units-and-si-prefixes) | `linear-only` | pending | 0 | 3 |
| `logarithmic-units` | levels through a logarithm (dB, Np) |  |  | planned |  |  |
| `currencies-and-calendars` | currencies as dimensions converted by dated rates; calendar units as points and durations |  |  | planned |  |  |

Anchors from `gda-dectest` are fetched (tools/fetch-gda.sh) and counted at generation, not here.

## Outside the theory

- **measurement**: quantities are exact values, not measurement results: digits imply no resolution or uncertainty (the GUM is a future capability)
- **engineering**: codecs, representations, cost and range are engineering, specified as laws and levels, not as a capability of the theory
