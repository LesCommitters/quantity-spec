# Changelog

A minor version changes outcomes, a patch only adds cases or features; within a version, a suite's bytes are fixed (suites.lock). The decisions behind each
change are in [docs/decisions.md](docs/decisions.md).

## 0.11.2

A patch: no outcome changes. The family `integer-quotients` (D92): an integer divided by an integer, rounded to a
whole number by every mode, ties at ±½, a negative dividend or divisor, integers past 2^53; a zero divisor refused.

## 0.11.1

A patch: no outcome changes. A case names the host capability its input needs (`requires`, D91): the unbounded
duration of `fromDuration` is `unbounded-duration`. A runner whose host lacks it skips that case, by name, and no other.

## 0.11.0

A minor version: the quantity-lean suite's outcomes change, no theory outcome does. The profile quantity-lean selects
every operation of quantity-ts, with its levels: kinds told apart (`dimensions-only` dropped), no logarithmic units
(D90).

## 0.10.0

A minor version: outcomes change. Writing keeps the kind (D88): a value is written in a text of its kind, else of
none, never of another's (`1000 N·m` stays `1000 N·m`, not `1 kJ`; a value of no kind is `1 s^-1`, not `1 Hz`); an
explicit preference or ladder naming another kind is not used. Writes follow the theory at every level: the profile
quantity-ts no longer declares `dimensions-only`. A declaration may name kinds, and a merge refuses a text naming two
(D89). New families and codecs hold both.

## 0.9.6

A patch: no outcome changes. The profile quantity-ts selects `isMultipleOf` (D85), whose cases 0.9.5 added to the
profiles that select every operation but not to it.

## 0.9.5

A patch: no outcome changes. A quantity is a multiple of a quantum when their ratio is an integer (D85): the new
operation `isMultipleOf`, checked as `round` is (a quantum of another dimension refused, one not positive
out-of-domain, a point refused), and laws that every rounding to a quantum is a multiple of it and that multiples are
closed under sum and difference (findings F075 to F085).

## 0.9.4

A patch: no outcome changes. A conversion rounded to a quantum that is not positive is `out-of-domain` (D84), now held
by a case for `convertRounded` as for `divideRounded` and `ratioRounded` (finding F074).

## 0.9.3

A patch: no outcome changes. A rounding names its step by a quantum or a scale (D84): `convertRounded`,
`divideRounded` and `ratioRounded` take `quantum`, a positive quantity of the result's dimension, in place of
`scale`; both at once is malformed. Findings F063 to F073; the D83 laws gain the quantum as a third side.

## 0.9.2

A patch: no outcome changes.

- Points are ordered (D82): `between` and `clamp` on points of one dimension, the bounds included, an empty
  interval `out-of-domain`, a difference among them refused; families `affine-between` and `affine-clamp`, findings
  F059 to F062.
- A scale is a quantum (D83): laws equate `convertRounded`, `divideRounded` and `ratioRounded` to `n` decimals with
  `round` of `convert`, `divide` and `ratio` to the quantum 10^-n of the unit, in every mode.
- A profile that leaves out the operation of a law's first side leaves out the whole law, never a group with no
  first case (invoices-ts and quantity-lean have no `ratioRounded`).

## 0.9.1

A patch: no outcome changes. A round trip states how its codec writes (D81): the boundaries' round trips by `plain`
and capability C191 give `write: "fraction"` in their options, and a round trip by a codec writing nothing with no
`write` stated is malformed, as an encode is.

## 0.9.0

A minor version: outcomes change. A codec states how it writes an amount with no finite decimal (D79).

- Option `write`, with no default: `fraction` (exact: a decimal where one is finite, else a reduced fraction, read
  back) or a precision, its mode required; one per dimension with `*` for the others (amends D54). `fractions` and
  `precision` are withdrawn, no longer options; units-golden's codecs are read as their `write`. A
  notation stating no `write` reads and merges, and writes nothing; a case gives its codec's `write` in `options`.
- Rounding mode `unnecessary`, for every rounding and a codec's precision: the value when no rounding is needed, else
  the new reason `inexact` (after `irrational`). Findings F054 to F057; cases for `divideRounded` (with and without a
  unit), `ratioRounded` and `prorate`, each exact and inexact.
- A codec states only the options there are (D80), as a reading does: another key, `precision` or `fractions`
  included, makes it invalid rather than ignored (codecs `precisionWithdrawn`, `unknownOption`). An encode by a codec
  stating no write, without `options`, is malformed, now held by a case (finding F058).
- Reading excess decimals under a precision by `unnecessary`: refused (`excessDecimals`) even where the reading
  rounds them, now held by cases (codec `centsExactlyRounding`).
- Encode outcomes: units-golden's cases are written `fraction`; 274 refusals `non-terminating` became fractions
  (`125/36 m·s^-1` for 12.5 km/h in the base unit), 12 `out-of-range` (TW25); every decimal unchanged.

## 0.8.0

A minor version: outcomes change. The TypeScript library's coverage under these suites alone left 871 items
unreached; each is now reached by a case or proved unreachable ([docs/coverage-candidates.md](docs/coverage-candidates.md)),
the cases landed component by component (D48). Reading the whole range (D49) is decided but not yet in the
readings' defaults: it lands with the text component's options, in a later version.

- A writing is a function of the value (D78): `as-is` withdrawn (a codec naming it is invalid), the default unit
  `base`; encodes have orbits, a writing differing on one is refused by the generator; a vocabulary's writings (TV4)
  and merge conflicts concern the units a codec chooses unnamed; a codec reads with its own vocabulary; the reader
  bounds a unit's power of ten (TR20) and `compact` chooses only units its codec reads; spec/options.json is the
  specification's own.
- Significant digits (D77): `precision: { significant, mode }`, rounded in the unit written, a carry dropping a
  decimal; read at the same digits (TR19).
- The property entries-agree (D76): an implementation's entry points (a codec, its pair, its compiled writer, its
  schema) answer alike.
- Unit ladders (D73), codec vocabularies and pairs (D74), the host contract (D75).
- Compact writing (D65): TW22 everywhere, declared symbols only (`5 dm`, `123456.789 km`; no longer `Mm`, undeclared),
  a composed unit with one prefix in its numerator (`10 MV/m`); TW23's plainest composition defined; `MV` declared;
  the property texts-reread holds every expected text to read back to its value; quantity-ts gains the op `write`.
- Codec options (D64): a codec's validity is derived from its options and the vocabulary, and checked against the
  flags of the codecs; 23 invalid codecs (spec/codec-rules.json), one per rule, and 2 valid ones in the round trips.
- Merging (D63): op `merge` unites two vocabularies or refuses a conflict (TV3), the same in either order (property
  `merges-commute`).
- Declarations (D62): op `declare` states the vocabulary a definition makes (each symbol's unit, the symbol each unit
  is written with) or that it is malformed (TV1, TV2, TV4 and TV6 of text.md, decided).
- Points (D61): the temperature scales declare their lowest point, absolute zero, and a point below it is
  `out-of-domain` (D52 decided it; the suite held such points, I28); `pointText`, a point's canonical text; a point is
  written by its coordinate (`-40 °C` written as given was `233.15 °C`); the affine families cross scales, and the
  order predicates take points.
- The property `observers` (D60): comparisons agree with their operands' values, and an implementation's equality,
  hash and orders on quantities and dimensions are held to the axioms of an equivalence and a total order.
- Canonical text (D59, I10, I27), new operations: `unitText` (a unit's dimension and exact factor, `m·s^-1×5/18`) and
  `canonicalText` (a quantity's value in the base unit, plain digits or `p/q`: `1 km` is `1000 m`), out of range past
  a power of ten of 1,000,000 in the normal form.
- Limit values stated (D58, I24): a limit case answered with a value must give the `limit`, in the normal form
  `q · 10^e` by equality, or by its probes (spec/probes.json) where it passes a thousand digits or is a rounding to
  `10^300` decimals; integers in a limit are decimal texts. Strict reading of fields (I25, the rule
  `no-silent-default`), and every JSON number reads back as its writing (I26): the scale `1e300` is now its digits.
- Operations, cases in existing components: rounding ties past 2^53 (half-even, half-odd, half-ceil), quanta zero
  and negative, floor, ceiling and toward zero; divideRounded of digits past 2^53 by a negative divisor, and with
  no unit asked, which rounds in the base unit (D55); comparisons of negative amounts orders of magnitude apart;
  allocation in a quantum zero, negative or not dividing the amount, and by ratios past 2^53 written as digits;
  sums in a unit asked and across 2^53. Limits: powers whose exponent leaves every range, a power of a unit's
  factor past its bound, values held beyond the range, sums of terms millions of digits apart that cancel or
  not, a rounding to two million decimals; a limits line now carries `unit`, `scale` and `mode`.
  Run on the TypeScript library, they revealed two inconsistencies, both the library's (I15, I16 in the coverage
  candidates): a rounding with no unit depended on the units the arguments were written in, and a power on the
  unit a value was written in. A ratio may be written as a string of digits (schema format `natural-digits`).
- Dimensions, units, dimension checks and views (D56), new operations: `dimension` (a text or a map of exponents to
  its normal form, and the texts refused), `exponent`, `scale` (the exponent of a power of ten), `unitOf`,
  `unitPow`, `unitMultiply`, `unitDivide`, `unitEquals`, `hasDimension`, `refine`, `refineUnit`, and `view` (the
  optional and result views of an outcome keep it). Exponents and scales past ±9999 are limit cases. Quantities of two
  dimensions are refused by the library itself, not before the call: cases of allocate, split, ratio and sumAll across
  dimensions join those of sum, subtract, compare, min, max and round. Run on the TypeScript library they revealed
  three inconsistencies (I17 to I19 in the coverage candidates): its `Order` ranks two dimensions where the
  specification's `compare` refuses them (the runner called the wrong function), `toScale` of an integer past the safe
  integers answered `out-of-domain` for `out-of-range`, and a dimension's text with an exponent past them was
  `invalid` where a sum past them was out of range.
- Operations the specification states for the first time (D57), new operations: `sign`, `isZero`, `isPositive`,
  `isNegative`, `abs` (cases), `isLessThan`, `isLessThanOrEqualTo`, `isGreaterThan`, `isGreaterThanOrEqualTo`, `times`
  (a scalar as an integer of any size, a decimal in text, or a host number), `ratioRounded`, `remainder` and
  `divideAndRemainder` with a `convention` (floored unless given: D50), `decompose` (mixed radix), `partition`,
  `prorate`, `clamp`, `between`, `equalsWithin`, `equalsWithinRelative` with a `relation` (Knuth's approximately and
  essentially equal: D51), `sumByDimension`, `product` (the reducer), `dimensionProduct`, `canonical` (the canonical
  form of a value) and `compact` (the writing in the compact unit); a write policy `fractions` (TW24); a rounding's
  scale may be a number with a fraction, which is `out-of-domain` (schema `scale` is a number). The boundary
  classes cross nine more templates. Run on the TypeScript library they revealed inconsistencies I20 to I22, and
  I5, I6 and I7 judged earlier (a remainder's sign, an empty range, a relative tolerance): all the library's, and
  fixed there; I23 is the specification's own, left to the text component.

## 0.7.1

A patch: cases added, no outcome changed. The capabilities state the range every implementation holds exactly,
adjusted exponents within ±9999 and up to 10000 digits, yet one case reached its edge (`1e9999 m + 1 m`) and the
longest amount had 8000 digits: a library bounded short of the range passed every suite. Eleven seeds now sit on
the edge, `1e±9999 m` and 10000-digit amounts at adjusted exponents 9999 and -9999, through comparison, sum,
subtraction, min, rounding and the plain codec's round trip, each result inside the range, so none may be
out-of-range (D47). Found by asking which corners the two libraries hit that the suites do not.

- docs/choosing.md said the amount × unit factor representation "writes as written", against the family
  notation-not-precision: 12.50 € and 12.5 € are one value. It keeps the user's unit, not the digits.

## 0.7.0

A minor version: a new level gives the cases with a level unit a new outcome. A second library run, the
TypeScript module Quantity under its own profile (`quantity-ts`), found that a library holding points but no
logarithmic units had no level to declare: `linear-only` lacks points, dates and levels alike. `no-logarithmic`
lacks levels alone, as `no-calendar` lacks dates (F053, D46); it refines, a level unit is unsupported under it, and
the properties holdable, level-direction and unsupported-first state it.


- units-golden's operation cases (vendored at d7f2997) are checked against the oracle at `decimal-amounts`: 363 of
  363 agree; a disagreement fails tools/check.sh (D44). No suite changes.
- The schema said a case's arguments are read as the plain codec reads them, yet the plain codec reads no space as a
  product, and C160 and the normalisation cases write `m s^-1` and `m·kg/(s^3·A)`. The schema now states the
  grammar the oracle reads, NIST SP 811 6.1.5 and 6.1.6: a product by a half-high dot or a space, at most one
  solidus, a denominator of several symbols in parentheses. Found by the Lean library's run.
- The drift rules are catalogued (spec/rules.json, D45): 25 rules, each with a planted error that tools/check.sh
  makes in a copy of the repository and requires its rule to report; each report names its rule.
- A profile for the TypeScript module Quantity (`quantity-ts`): amount and unit factor, its levels derived from what
  it holds.

## 0.6.0

A minor version: outcomes at two levels changed, and the expected outcome of a gain minus a level (F052, three
cases). The first library run against the suites:

- The Lean library Quantity, under its own profile (`quantity-lean`: amount and unit factor; levels derived from what
  it holds), agrees on 44,106 of 44,164 cases. The other 58 are triaged in the library's own list of
  disagreements, which its CI requires to match the run exactly: levels in dB, which it does not combine by
  reference (30); temperatures below 0 K, which it refuses, where the specification keeps the theory: a scale is an
  affine line, and negative absolute temperatures exist in physics (13: the library's to change or declare); a
  unit written as given, which it writes in its canonical form (2); exact constants, kinds and unit syntax its
  runner does not read (13).
- It found three specification errors no review or property had, each now a property or a rule:
  - `0 m^2` to the power `-1/2` was `division-by-zero` at `integer-exponents`, though `unsupported` precedes every
    reason (F051); the property `unsupported-first` states it for every level that lacks a capability, and found a
    second: a point unit asked was not refused at `linear-only` (C063 declares it).
  - `3 dB - 30 dBm`, a gain minus a level, was subtracted in the other order and gave `27 dBm`; a displacement minus a
    point is not defined, as `5 K - 20 °C` is refused (F052). The property `affine` states it for temperatures,
    levels and dates.
  - The calendar month was known to the oracle but named in no vocabulary file, so a library could not tell it from
    a malformed unit. spec/vocabulary/calendar.json declares it; a rule requires every unit an input uses to be named
    in spec/vocabulary.
- docs/capabilities.md computes, per profile, the representations it chose and what they hold, and each level it
  declares with the cases it replaces and their share: the trade-offs of each strategy, from the suites.

## 0.5.0

A minor version: accepted outcomes added at a level; no expected outcome changed. The checks become one structure:

- spec/properties.json states what every suite satisfies, as propositions a library's property-testing
  interpreter runs too: `holdable`, `level-direction`, `groups`, `profile-levels`. Each has a checker and a planted
  error (QuantitySpec/Properties.lean); the generator refuses a violation, and `lake exe docs` a property with no
  checker, a level a table omits, a property that examines nothing or catches its planted error in no suite. The
  generator's separate rules for groups and profile levels are now these properties.
- Found by `holdable` on its first run (1805 cases in the exact suite): at `decimal-in-base` the statistics (mean, variance, sample
  variance), a power with a rational negative exponent (`(9/4 m^2)^-1/2`), and a rational quotient of ℚ(π)
  (`1 ° ÷ π/2 rad`) had no level. The quotients are one list, the oracle's and the catalogue's (a drift check); C131,
  C133 and C176 declare the level.

## 0.4.1

A patch: no expected outcome changed; profiles declare levels their representations need. From a tenth review (five
drifts, two weaker items):

- Groups: one expected outcome, and at a level each member gives the group's outcome there or a reason (a law side
  through `1 km ÷ 3` at `decimal-in-base`); said so in the README and the schema, checked over every suite.
- Profiles whose representations hold no value of ℚ(π) (science-exact, ledger, invoices-ts) declare `rational-only`;
  a rule now requires it, as it does `decimal-amounts` for representations holding no rational.
- The schema's `irrational`: no value in ℚ(π), and at a decimal level none rational.
- Citations: C053 cites NIST SP 811 chapter 4 (the steradian a special name for one); C158 Appendix B.8, whose day,
  hour and minute rows are now quoted (read from the page); C023 and C024 say where dBm's reference comes from.
- The class predicates names its tests and their outcomes; a rule: a family or a test a class's generator names is of
  that class.
- Floats in: not yet specified, now said (docs/next-specs.md); `bounded-range` is parametric, never declared, and a
  profile declaring it is refused with that reason.

## 0.4.0

A minor version: accepted outcomes added at a level. No expected outcome changed. From a ninth review (six drifts):

- Sequences have levels: at `decimal-amounts` a posting, an addition or a quantum that is rational with no finite
  decimal is `non-terminating` and changes nothing (test first, F046). The ledger profile, in cents (fixed quantum,
  coefficient and exponent: decimals only), declares `decimal-amounts`; a rule: a profile whose representations hold
  decimals only declares it whenever its suite has such values.
- Claims made true: connectives with a true right operand, so all nine operand pairs in each logic (`every` has a new
  axis, `outcome`); an allocation into no parts (F047); the rounding laws carry `class:rounding-symmetries`, the limits
  `class:range`. Texts made exact: statistics (no nonzero rational deviation of three of its values), the
  symbolic-arithmetic families, allocation-ties (the paradoxes are anchors), sequences, zero-parameters.
- Irrational is not non-terminating: a value of ℚ(π) a decimal level cannot hold is `irrational` there (the amount
  in the unit asked at `decimal-amounts`, a quotient in the base unit at `decimal-in-base`); test first, F049, F050,
  and the levels of C002, C010, C011, C077.
- F044 and F045 move to a class of their own, result-conversions. complex-order writes `j`, as the theory does (its
  cases renamed; orbits are seeded by the text, so its orbit variants are redrawn).
- Against 0.3.5: no expected outcome changed in any suite; levels added only (`irrational` at the decimal levels,
  `decimal-amounts` on sequences).

## 0.3.5

A patch: cases added, no expected outcome changed. From an eighth review, of what no review had reached (anchors,
regressions, vocabularies, codecs, options, family templates): seven drifts, all in family and class texts.

- Levels: exact in B and dB at powers of ten, in Np only at a ratio of 1 (1 B = ½ ln 10 Np), as the oracle always
  gave; the texts said every power of ten. Zero is out-of-domain, now said.
- Claims made true: exponents equal in exponent-edges; kind pairs compared across all three pairs; points and
  differences in max (affine-max); a velocity through preferredKmh in round-trips. powers-at-zero says minus one too.
- Disputes cite the tests they rest on (F012, F014).

## 0.3.4

A patch: cases added, no expected outcome changed. From a seventh review (eleven drifts past the checks):

- Oracle: a product converted into a unit of another dimension is refused, as a quotient or a power always was (the
  unit was ignored); test first (F044), with F045.
- Malformed captured tests carry their `capability:` (15 cases). C026 drops a `kind` no conversion reads; the schema
  says which operations read `kind`.
- Texts made true: translation symmetry by mode (F018–F020, the rounding theory), the full order of reasons (F001–F005),
  the tie rule a rule (F021–F023), no `base units` writing policy, a year twelve months (no unit of its own), the
  modes symmetric under reflection (spec/laws.json), the Gda header's three exceptions.
- validate reads no `pattern`; it now checks a format beside every pattern (`positive-rational`, `integer-digits`,
  `regression-id`, and `date`, which was declared and never checked), and an unknown format fails.
- Checks: every captured test's case carries its capability; a decision ordering reasons orders all of them; a
  decision naming a choice names a choice point; every schema pattern stands beside or under a checked format.

## 0.3.3

A patch: cases added, no expected outcome changed. From a sixth review (nine drifts past the checks):

- Prose called the tie rule, rational exponents and the precisions choices; spec/choices.json has one choice point
  (quotients). Reworded; and a rule: a sentence saying "is a choice" or "as a choice" names a choice point.
- F013's decision named decimal-amounts, its level is decimal-in-base; the ratio disputes named one of their two
  levels. Rules: a level a decision names is one its row declares; a dispute's argument names exactly its case's
  levels (a disputed anchor is joined to the suite by its operation and arguments).
- Classes claiming an operation now say where it comes from: a family, or the tests and seeds they name. Ratios and
  conversions through the denominator classes are generated (denominator-classes-ratio, denominator-classes-unit).
- README: generators for the passive groups (the others as laws); `capability:` on review tests too. The schema says
  a roundTrip orbit forms no group. AGENTS: a regression's class when known.

## 0.3.2

A patch: cases added, no expected outcome changed. From a fifth review, which looked only for drift past the checks:

- Oracle: a result written under a policy in a unit of another dimension is refused (`1 m + 1 m written as given in
  s` gave `2 s`); test first (F042), with F043 for the positive case.
- Specified, never tested, now tested: the writing policy `as-given` (the `write` operation, and results of quotients);
  currencies mixed in min and max; the cost of subtract. The cost theory names normalise, which it measured.
- Schema: `unbalanced` is no step outcome: a trial balance is always balanced, every unbalancing posting refused (the
  oracle now treats an unbalanced trial as a broken invariant); `in` is positive, as described.
- Checks: every value a schema enumeration allows is shown by some case (a combined outcome such as
  `value-or-out-of-range` shows both parts). The four rules of 0.3.0 confirmed by planted errors.
- `lake build` builds every tool (generate, gda, docs, validate), so no check runs a stale binary.
- AGENTS names the `quoted` field (the date read); docs/sources.md says its table is where the theory comes from,
  the cited sources a subset.

## 0.3.1

A patch: no outcome, level or case changed; law cases gained a class tag.

- Claims of a whole set are propositions, checked. A class or family text saying every, each or all states, in
  `every`, the axes it covers (operation, mode, codec, exponent, month, date, arguments, unit, minor unit, levels) and
  the set on each (a list, or `modes`, `codecs.valid`, `minor-units`, `months`, read from the specification); the
  class's cases, or the family's varied values, must show every member. 39 propositions in 27 texts now hold (corrected in 0.3.2: this line first said 26); texts that could not
  be stated so were made exact instead (factor-exactness, normalisation, range, writing-compact, reason-pairs).
- CI: tools/check.sh on every push and pull request, and weekly (.github/workflows/check.yml); the append-only
  checks compare with the state before the push (CHECK_BASE), not with the pushed commit itself.
- laws-at-zero held one case: the law instances at a zero divisor, a tie and crossing zero are marked `at` in
  spec/laws.json and their 199 cases carry the class.

## 0.3.0

A minor version: one accepted outcome changed. A ratio is a quotient, so at the level `decimal-in-base` a ratio with
no finite decimal is `non-terminating`, as a division always was (`1 m / 3 m` now lists that level, like `1 m ÷ 3 m`).
No expected outcome changed. From a fourth independent review, over the whole repository:

- Claims made true: the month ends of every month (30-day months, common-year February); round trips through every
  valid codec (28); currencies mixed in every binary operation; kind pairs in subtract, min, max and ratio; rounding
  idempotent for all ten modes (spec/laws.json).
- Features: every `normalise`, `roundTrip` and `sequence` case carries `normalisation`, `codecs` and `state-machines`
  whatever produced it; an anchor's case carries its `anchor` id.
- Corrected: the strategies of spec/groups.json (`products` as generated, `sampled` described, `extremes` as the limits);
  the capabilities page counts review tests; the rounding mode, the writing policy and the tie rule are parameters
  and rules, not choices; calendars declare `linear-only`; the ledger profile no longer declares a level none of its
  operations reaches; C177 is the sample variance; C020, C026 and C079 in their classes; class texts that said
  "every" where they generate a part; the README and the brief fetch the decimal testcases before generating.
- Checks: a profile's levels apply to some case; a capability's choices are choice points; every generated orbit
  strategy is described; every operation nested in arguments is named by the schema; current prose names no other
  version of the specification.

## 0.2.4

No outcome of a 0.2.3 case changed (checked case by case). From a third independent review (the seeds, regressions,
representations, kinds and calendar) and an inventory of every spec file:

- Representation families that claimed more than they generated now generate it: sums across units whose factors have
  numerators (`factor-numerators-summed`), sums of fractions with large coprime denominators (`large-coprime-sums`),
  and allocations of amounts one quantum below, at and above a whole (`quantum-edges-allocated`); the other
  descriptions say what their values are (exponents far apart or equal; 2^52 + 1/2 beside 2^53; half-quantum ties).
  The `exponent-edges` cases are renamed (`, exponent edges`).
- The codec features are defined: spec/features.json, vendored with spec/codecs.json and spec/options.json from
  units-golden (CC0) at a pinned commit (spec/vendored.json), each checked against spec/vendored.sha256.
- Checks: vendored files unedited; codec features and option keys defined by the files vendored with them; no spec
  file read by no code and named by no file (spec/vocabulary/calendar.json is now cited by the oracle it describes).

## 0.2.3

No outcome of a 0.2.2 case changed (checked case by case); found by a second independent review, of the data against
itself and against its sources. One case renamed: C149's `about` now says what its case computes, `(1 m < 1 s) or
(1 < 1 m ÷ 0 m), strict`.

- Families that claim every rounding mode vary all ten (`minor-units`, `symbolic-rounding`); the differences and
  means of levels have families of their own (`level-difference`, `level-mean`), as their class said.
- The defining constant Δν_Cs has its test (C193): every defining constant is now tested.
- Malformed tests spell their outcome `"malformed"`; C101 and C127 declare the levels the oracle gives them.
- Corrected metadata: the generated flags of twenty tests, the source of F035–F037 (one id, not two joined), the
  capability of F005, F016 and F031, the class of C071–C073. (This entry first said the bar and the Gal were
  wrongly cited to the SI Brochure's Table 8; the brochure itself lists both there, and their citation is unchanged.)
- Sampled orbit variants are drawn per seed (from the profile's seed and the seed's name), so adding a seed no longer
  redraws the others: this version redraws them once, under new names; from now on a seed's variants keep theirs.
- Checks: a test's `generated` flag equals whether the suite holds its case from elsewhere; malformed tests are held
  to the oracle's levels; a family claiming every mode varies every mode; every review row's source exists.

## 0.2.2

No outcome of a 0.2.1 case changed (checked case by case); found by an independent review for drift.

- One case per `about`, as the schema says: a case reached twice (a seed that is also a captured test) is one case
  with its tags joined (109 duplicates merged in `exact`: 42,446 cases became 42,337, then 42,338 with C192); two different cases under one name stop the build.
- The seventh defining constant, `[K_cd]` = 683 lm/W, in spec/vocabulary/constants.json, with its test (C192).
- The schema: the never-generated `choice` field removed; `$id` is the file's name; `n`, `scale`, `unit` and `kind`
  name every operation that uses them.
- Checks: a field's description names every operation the suite uses it with; a bare file name names a file of the
  repository; links, heading anchors and what links point at are checked by cairn (@sledorze/cairn 0.14.0, Node
  required).

## 0.2.1

No outcome of a 0.2 case changed (checked against the v0.2 release assets, case by case).

- Round trips are a generation class: their cases carry `class:round-trips`; one test captured (C191, NIST SP 811
  7.1: a value is independent of its writing).
- The reasons' precedence published as the oracle applies it: `unsupported` first (a level answers before the
  operation). The schema listed it last.
- The outcome formats have one source, the schema; [docs/capabilities.md](docs/capabilities.md) renders them from it (its reasons line was
  empty).

## 0.2

Outcomes that changed since 0.1, so a library conformant to 0.1 must be checked again:

- **Unit notation** (D17, D23): a space multiplies unit symbols as the half-high dot does (`1 m s^-1` = `1 m/s`);
  `/m` is malformed, not `1/m`; a solidus is never repeated; abbreviations (`sec`, `cc`), compound prefixes and lone
  prefixes are malformed. New symbols: `l`, `dm`, `Gal`, `au`, the defining constants (`[h]`, `[hbar]`, `[e]`, `[k]`,
  `[N_A]`, `[c]`, `[Δν_Cs]`), `eV`, `N·m`.
- **Kinds** (D15, D21): a value may declare its kind (`{value, kind}`); a ratio unit names its kind (`1 rad + 1 m/m`
  refused); `N·m` and `J`, `Hz` and `Bq`, `Gy` and `Sv` are different kinds.
- **Temperatures** (D16): °F and °R, points converted across scales.
- **Malformed requests** are an outcome (`"expect": "malformed"`): an unknown mode, unit or logic is never defaulted.

New capabilities and operations:

- `normalise` (D14); writing policies, `write` (D12); `pow` with rational exponents; ℚ(π) values (`1/180·π`).
- Logarithmic units: `level`, `levelRounded`, `levelSumRounded`, `levelDifferenceRounded`, `levelMeanRounded`.
- Calendars (`plusMonths`, dates as points) and currencies (`roundMinor`), now two capabilities (D24).
- Cost (D19): cases carry `cost`; the bound is checked by growth.
- State machines (D20): `sequence` on a ledger or an accumulator, each step's outcome.
- Products (`product`, the empty product), complex quantities (`{re, im}`, `parallel`, `abs`, `equal`; no order),
  statistics (`mean`, `variance`, `sampleVariance`, `stdev`), logic (`less`, `equal`, `and`, `or`, `not` under a
  declared `logic`) (D22).
- New reasons: `irrational`, `unsupported` (at a level). New outcome forms: points, complex values, levels, dates,
  texts, booleans, sequences.
- Levels a library may declare: `rational-only`, `integer-exponents`, `linear-only`, `no-calendar`, `no-state`,
  `no-complex`, `dimensions-only`, besides `decimal-amounts`, `decimal-in-base` and `bounded-range`.

Contract:

- Licensed under the Apache License 2.0.
- [schema/case.schema.json](schema/case.schema.json) describes every generated case (it described 55% of them); [tools/check.sh](tools/check.sh) validates every
  suite against it.
- suites.lock records each profile's suite (cases, SHA-256): a change of outcome fails the check until the lock, and
  the version, are updated.

## 0.1

The first generation: the four arithmetic operations, conversion, comparison, rounding, allocation, round trips,
consumed by the TypeScript and Lean libraries.

<!-- reviewed at spec 0.11.2, content 5d1b5300897a31ca -->
