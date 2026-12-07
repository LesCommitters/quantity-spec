# Coverage candidates: what the specification adds so that every branch is reached

A dated record of step 2 of [suite-plan.md](suite-plan.md). On 2026-12-06 the TypeScript library (effect-quantity at
`ba41db4`) was run against this specification's suite alone. It left 664 branch arms and 207 functions unreached:
871 items. The rule is the user's: every item is fixed, with no exemption and no allow list. For each item, a
candidate was pondered, grounded in theory, and probed on the library. Every item is in the ledger
[spec/findings/coverage.jsonl](../spec/findings/coverage.jsonl), exactly once, with its reach, candidates and
grounds.

| Verdict | Items | Meaning |
| --- | --- | --- |
| case | 360 | a case in a component the specification has |
| component | 484 | a capability the specification does not cover yet: a new component |
| unreachable | 27 | proved unreachable: the library drops or simplifies the code |

## 1. Inconsistencies, judged against the standards

The candidates were probed, and some answers disagree with the specification or with theory. Each disagreement is
judged on the most used standard for its subject, not in favour of either party.

| # | Inconsistency | Standard | Verdict |
| --- | --- | --- | --- |
| I1 | The library reads `1.5·10^3 m`: its amount pattern takes `·` as a times-ten sign | SI Brochure 5.4.6: "When multiplying numbers only the multiplication sign × should be used. For example, 25 × 60.5 but not 25 ⋅ 60.5" | **library**: drop `·` between numbers; the grammar (TR2) is right |
| I2 | The library refuses every compound with a dimensionless part, so `22° 12′` is refused | SI Brochure 5.4.3: "only one unit is used… An exception to this rule is in expressing the values of time and of plane angles using non-SI units" | **library**, where a vocabulary declares `°` `′` `″` with exact factors; the TypeScript profile cannot hold π, so a profile case declares the degree as its own unit |
| I3 | `spec/options.json` bounds reading at `maximumExponent` 1000 and `maximumLength` 1000, but the specification's range (D47, `limits.jsonl`) holds exponents to ±9999 and 10,000 digits, and its own seeds read `1e9999` | the specification against itself: a value it requires to hold must be readable and storable | **specification**: the defaults admit the whole range (exponent 9999, length past 10,000 digits); TR20 and [persistence.md](persistence.md) follow |
| I4 | A unit's exponent bound is checked per written factor: `m^1000·m^1000` reads as `m^2000` | TR20 bounds a resource; a bound on what is written can be bypassed by repetition | **library**: the bound applies to the unit read, after combining |
| I5 | `remainder(-7 m, 2 m)` is `-1 m` (truncated) | no single standard: Knuth TAOCP 1.2.4 defines `x mod y = x − y⌊x/y⌋` (floored); Boute (1992) argues for Euclidean; C and ECMAScript truncate | **specification gap**: a named choice (`truncated`, `floored`, `euclidean`) in [spec/choices.json](../spec/choices.json), floored by default after Knuth; a library declares its choice |
| I6 | `clamp` with the maximum below the minimum answers the maximum | an empty interval has no point to clamp to; C++ `std::clamp` makes it undefined, Rust's `clamp` panics | **library**: refuse, `out-of-domain` |
| I7 | `equalsWithinRelative` tests `2·\|a − b\| ≤ r·(\|a\| + \|b\|)`, the mean of the magnitudes | Knuth TAOCP 4.2.2 defines two relations: approximately equal, `\|u − v\| ≤ ε·max(\|u\|, \|v\|)`, and essentially equal, with min. Python's `math.isclose` (PEP 485) uses max | **library**: the mean is no standard's; the specification names Knuth's two relations, approximately equal by default |
| I8 | `defineUnit` throws on a factor past the bound; `convertRounded` throws on a scale that is not an integer, where `divideRounded` answers `out-of-range` | the library's own contract (refusals are values) and the specification's reasons | **library**: answer `out-of-range` |
| I9 | `QuantityPoint.format` writes `0 °C + 1 K×5/9` for an amount with no finite decimal; no reader reads it | TW21: a writer writes only what its reader reads back | **library**: the outcome is `non-terminating`, or a fraction where the codec writes fractions |
| I10 | `format` switches to `1e+20 m` beyond 15 digits | SI Brochure 5.4.4 and 5.4.6 write numbers in decimal digits, or with `× 10^n`; `e` is a computer notation (TR1 reads it, no TW writes it) | **library**: canonical text in decimal digits at every exponent |
| I11 | Points below absolute zero are accepted (`-300 °C`) | the SI defines thermodynamic temperature from the kelvin, `T ≥ 0`. Negative absolute temperatures of spin systems are not thermodynamic equilibrium temperatures | **specification and library**: a scale may declare its lowest point; the temperature scales declare 0 K; below it, `out-of-domain` |
| I12 | A host double as a factor (`timesNumber(q, 0.1)`): its shortest decimal or its exact binary value | IEEE 754 holds the binary value; ECMA-262 `Number::toString` gives the shortest decimal that reads back to it | **specification gap**: a double means its shortest round-trip decimal, the number its writer wrote |
| I13 | Precision is one setting per codec, but money needs per-currency minor units (EUR 2, JPY 0, KWD 3) | ISO 4217 minor units, already in [spec/vocabulary/currencies.json](../spec/vocabulary/currencies.json) | **specification gap**: precision keyed by dimension |
| I14 | `decode("5 m", {})` and `Dimension.parse(5)` throw | reachable only against the host's types, but a published package has untyped callers | **neither**: a value outside the declared type is a defect and throws; a refusal names a reason of the theory. An adapter contract (host interface) pins it |

Two more were revealed when the first cases ran on the library (2026-12-06):

| # | Inconsistency | Standard | Verdict |
| --- | --- | --- | --- |
| I15 | `divideRounded` with no unit asked rounds in the unit the quotient is held in: one value, `1 km ÷ 3 m`, gave 0, 333, 334, 335, 400, 500 or 1000/3 depending on how its arguments were written | the specification's value-normality (an outcome is a function of the values) | **library**, and the case was missing: [decisions.md](decisions.md) D55, decimals of the base unit |
| I16 | `pow` of `1 mi` to 4000 was `out-of-range` and of `1609.344 m` a value: the bound on a unit's factor applied to the unit the value was written in | the property `groups`: every writing of a value is answered alike | **library**: a factor that cannot be raised, when it is an integer times a power of ten, is raised in the base unit |

Three more were revealed when the cases of dimensions, unit algebra, dimension checks and outcome views ran on the
library (2026-12-06):

| # | Inconsistency | Standard | Verdict |
| --- | --- | --- | --- |
| I17 | `compare` of `1 m` and `1 s` gave `-1`: the runner called `Quantity.Order`, which ranks two dimensions (a total order to sort a mixed collection), where the checked comparisons (`isLessThan`, `isGreaterThan`) refuse them | dimensional homogeneity: only quantities of one dimension compare (the capability dimensional-analysis); a total order over every dimension is a host's sorting utility | **runner**: the specification's `compare` is the checked comparison, and `Order` is held to agree with it within one dimension; the library keeps its documented order. [decisions.md](decisions.md) D56 |
| I18 | `toScale(2 ** 53)` answered `out-of-domain` | the reasons of the theory: a power of ten with an integer exponent is a unit (the domain is the integers), and an integer a number cannot hold exactly is `out-of-range`; `out-of-domain` is for `1.5`, NaN and infinity | **library**: `toScale` answers `out-of-range` for an integer past the safe integers |
| I19 | `Dimension.parse("m^9007199254740992")` failed with `invalid exponent "9007199254740992"`, naming a well-written integer as malformed, where the sum `m^9007199254740991·m` said the exponent must be a safe integer | the same: a well-written integer past the range a host holds is out of range, not malformed | **library**: the message names the range, and the specification's `out-of-range` is mapped from it |

Four more were revealed when the cases of the operations ran on the library (2026-12-07):

| # | Inconsistency | Standard | Verdict |
| --- | --- | --- | --- |
| I20 | A rounding's scale of `1.5` answered `out-of-range` (`divideRounded`, `ratioRounded`) or threw (`convertRounded` before I8), as a scale of `1e300` does | the reasons of the theory: a parameter outside the operation's domain is `out-of-domain`, a whole number past what is held `out-of-range` | **library**: a scale that is no whole number is `out-of-domain`, before a zero divisor; a whole number past the safe integers `out-of-range`. [decisions.md](decisions.md) D57 |
| I21 | `equalsWithin` and `equalsWithinRelative` read a negative tolerance or rate as its magnitude | the same: Knuth's relations (TAOCP 4.2.2) are defined for a non-negative ε; reading `-ε` as `ε` answers a question nobody asked | **library**: `out-of-domain`. D51, D57 |
| I22 | `decompose`, `partition` and `prorate` answered `out-of-domain` or `division-by-zero` before a mismatch of dimensions in a later unit, breakpoint or quantum, and `prorate` a zero whole before a quantum that is not positive | the reasons' order, one for every operation: `refused`, then `out-of-domain`, then `division-by-zero` | **library**: the dimensions of every operand first, then the domain, then the zero |
| I23 | The `compact` writing of the oracle takes the unit from the symbol a value was written in (`5 kWh/km` is `5 Wh/m`) and prefixes the vocabulary does not declare (`1500 km` is `1.5 Mm`, `123456789 m` is `123.456789 Mm`) | TW22 chooses among the vocabulary's declared symbols of the dimension, and the writing of a value depends on the value only | **specification**, in the text component: the `write` suites say otherwise today, so the cases of `compact` here keep to values where both agree |
| I24 | A limit case accepted any value: `(1 mi)^4000` answered with any quantity passed | the cases state the outcome (D47 states the range, not the value) | **specification**: the `limit` field states the value, by equality or by probes (D58) |
| I25 | The oracle read a malformed `scale` (`-2`, `1.5` where it reads one directly) and several profile fields as `0` or empty | a field of the wrong type is malformed, never a default | **specification**: strict readers; the drift rule `no-silent-default` |
| I26 | A number past 2^53 − 1 written as a JSON number (`scale: 1e300`, a limit of `9007199254740992`) reads as another number in a binary64 host | the case must mean what it writes to every reader (D53) | **specification**: decimal texts; the generator checks every number reads back as its writing (D58) |
| I27 | `format` writes a quantity as held, `1 m×10^3` for `1 km` and `1 m·s^-1×5/18` for `1 km/h`, so equal values print differently; normalised, `1 km/h` is `2.5 m·s^-1×1/9` | a writing depends on the value only (TW22); ℚ's normal form is a decimal or `p/q` in lowest terms | **library**: `format` writes the canonical text, `1000 m`, `5/18 m·s^-1` (D59); the held unit is `formatUnit`'s |
| I28 | The specification wrote a point by its value in the base unit, not its coordinate: `-40 °C` written as given was `233.15 °C`; and it held points below absolute zero (`-459.67 °C`, `-273.15 °C - 5 K`), though D52 had decided against them | a point's writing is its coordinate on its scale, value less origin over factor (NIST SP 811 4.2.1.1); D52 | **specification**: fixed (D61); the library's SI scales declare their lowest point (I11) |

The proposal of hash-collision vectors for the host's own hash function was rejected: the specification follows
theory, not one host's hash. It states the law (equal values hash alike, distinct symbols never alias), and the
adapter finds its own collisions to exercise it.

## 2. The candidates as components

The candidates were proposed area by area; merged, they are 17 components. The first ten are theory: every library
runs them. The last seven are **adapter contracts**: stated without reference to any host, they bind a library's
host-facing layer (persisted forms, generators, compiled writers), and its runner exercises them.

| Component | Covers | Ground | Items |
| --- | --- | --- | --- |
| text | reading and writing cases (TR, TW), codec validity, a declarative unit chooser, precision by dimension (I13), derived and paired codecs | [text.md](text.md), the text plan | 225 |
| vocabularies | merging vocabularies and codecs (TV3, TV4), validation (TV1, TV2, TV6), a vocabulary listed as declared | TV rules; ISO 80000-1 for symbols | 103 |
| canonical text | the canonical text of a unit (`km/h` is `m·s^-1×5/18`) and of a quantity; `toString` and `toJSON` render it | the value model; I10 | 28 |
| dimensions | reading a dimension, its normal form, refusals, exponent bounds, the order | ISO 80000-1, dimension products | 18 |
| unit algebra | a unit's scale, power, product, equality | ISO 80000-1, 6.5 | 15 |
| operations | `sign`, `abs`, `times`, `ratioRounded`, remainder (I5), mixed-radix `decompose`, `partition`, `prorate`, `clamp`, `between` (I6), tolerance (I7), sums by dimension, reducers | Knuth TAOCP 1.2.4, 4.1, 4.2.2; largest remainder allocation as in [decisions.md](decisions.md); monoid laws | 139 |
| points | writing points, comparing them, subtraction across scales, unrounded conversion, the lowest point (I11) | the affine structure; SI temperature scales | 23 |
| observers | equality agrees with the value, equal values hash alike, the order's axioms, caches invisible (fresh and warmed answers agree) | equivalence and order axioms | 58 |
| outcome views | the optional and result views of an outcome keep it | the outcome model | 6 |
| dimension check | a mismatch of dimensions refused by the library itself, not by the runner | dimensional homogeneity | 10 |
| persistence (adapter) | stored forms, reduced factors (1 km/h as `5/18`), bounds (I3), amount-only forms, revival by profile | [persistence.md](persistence.md) | 56 |
| compiled writers (adapter) | an optimised writer answers exactly as the reference writer, case by case, also when code generation is unavailable | a differential contract | 69 |
| generators (adapter) | generated values stay within the range declared, and round trip | the representation's range (D47) | 39 |
| filters (adapter) | a host's validation filters agree with `compare` | the order | 21 |
| durations (adapter) | conversion to a host's duration is exact, or refused | the SI time units' exact factors | 14 |
| native scalars (adapter) | a host number as a factor (I12) | IEEE 754, ECMA-262 | 15 |
| host interface (adapter) | a value outside the declared type is a defect: it throws, never a refusal (I14); a host's own error propagates | Effect's convention for defects; a refusal names a reason of the theory | 5 |

Each group of the ledger names its component (`component`); the counts are computed from it and sum, with the 27
unreachable items, to 871. The unreachable items are in no component: each has its proof and the library's
simplification in the ledger.

## 3. Order of the work

1. **Library simplifications**: the 27 unreachable items go, each with its proof re-checked. Re-checking refuted two
   claims: `shift`'s zero test is reached by a precision with a minimum of decimals writing a zero (a text case),
   and `attempt`'s defect arm by a definition whose getter throws (host interface). Done 2026-12-06.
2. **Decisions** in [decisions.md](decisions.md): D48 (this rule and adapter contracts), D49 (I3, I4), D50 (I5),
   D51 (I7), D52 (I11), D53 (I12), D54 (I13); TR2, TR16, TR20 and the precision option restated in
   [text.md](text.md). Done 2026-12-06.
3. **Components**, each with its oracle definition, its seeds, its anchors where a source gives values, and the
   library runner. In order: operations, dimensions, unit algebra, canonical text, observers and outcome views, then
   text and vocabularies (with the [text plan](text-plan.md)), points, then the adapter contracts.
4. **The library's fixes** for I1, I2, I4, I6 to I11, each reproduced first by the specification's case.
5. **The thresholds** in the library's CI rise with each component and end at 100%: the same rule then holds for
   any code added later.

<!-- dated record, content 37484c5d296ed53c -->
