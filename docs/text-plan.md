# Text format: plan and tracking

Reading and writing quantities as text (`1 234,5 km`, `(12.50) €`, `½ h`) is specified today only by units-golden:
its README in prose, its option flags, and about 9,700 cases whose expectations no oracle derives. This plan brings
the text format into the specification the way values came in (D10): a normative description citing published
sources, an oracle derived from it, anchors from the sources, the units-golden cases checked against the oracle, and
then one dataset. Chosen 2026-12-06 over folding the cases in as data first: an expectation no oracle derives is a
claim, and the two libraries that pass the cases share a design.

## Steps

| # | Step | Status | Evidence |
| --- | --- | --- | --- |
| 1 | Inventory: every rule the codecs, options and readings imply, each sourced, deviating, or a decision to make | done 2026-12-06 | the inventory below; sources read 2026-12-06 |
| 2 | Normative description: [text.md](text.md) and a grammar, one section per rule, the rule identifiers below | in progress | text.md drafted 2026-12-06: the 55 rules, a reading grammar (W3C EBNF), sources quoted; cairn coverage ties text.md and this plan, and any oracle source `QuantitySpec/Text*.lean` to text.md (file granularity: a rule's own consistency is the oracle's tests, step 4) |
| 3 | Decisions: each open decision below recorded in docs/decisions.md, each deviation kept or corrected | in progress | D62 (2026-12-07): TV1, TV2, TV4, with op `declare`; D63: TV3, op `merge`; D64: codec options, validity derived; D65: compact by TW22, texts-reread |
| 4 | Oracle: a reader and a writer derived from the description (QuantitySpec), with properties: what it writes it reads back to the value; it reads or refuses by a named reason | done 2026-12-07 | QuantitySpec/Read.lean, op `read`, TR25 (D66); the writer: D65 |
| 5 | Anchors: texts and readings quoted from the sources (NIST SP 811 examples, CLDR patterns) | to do | |
| 6 | Triage: the units-golden text cases against the oracle; each disagreement settled by the description and its sources | decode done 2026-12-07 | 4,760 decode cases, 272 disagreements settled in D66; encode: D65 |
| 7 | Fold: the text cases in the suites (0.8.0), refusal reasons named, levels for the optional readings | in progress | spec/seeds/reads.jsonl: the decode texts, reasons named (D66); spec/seeds/encodes.jsonl: the encode cases (D67) |
| 8 | Libraries: both run the text cases from their profile suite and drop units-golden; units-golden archived | done 2026-12-09 | units-golden archived; only the vendored copy (spec/vendored.json) remains |

## Sources read

- **SI Brochure**, 9th edition (2019; BIPM PDF updated June 2026), sections 5.4.3 to 5.4.7, read 2026-12-06; and
  **CGPM 2003 Resolution 10**, the decimal marker, read at bipm.org.
- **NIST SP 811** (2008), Guide for the Use of the International System of Units: chapters 6, 7 and 10, read
  2026-12-06 at nist.gov. Where it and the Brochure differ, the Brochure, the international text, prevails.
- **Unicode CLDR 49** number data (cldr-json 49.0.0) for `en`, `fr`, `de`, `de-CH`, `en-IN`: symbols, decimal,
  percent, currency and accounting patterns, read 2026-12-06; and **UTS #35 Part 3** (Numbers), the grouping sizes.
- **Unicode Character Database 18.0.0** (its main data file): decompositions, general categories and numeric values, read
  2026-12-06.

## Inventory

Status: **sourced** (the rule follows its source), **deviates** (a codec or reading departs from its source: kept as
an option, or to correct), **decision** (no source settles it; to record in docs/decisions.md). A reading that
accepts more than a source writes is not a deviation: sources say how to write, readings say what else is accepted.

### Writing

| Id | Rule | Status | Source |
| --- | --- | --- | --- |
| TW1 | The unit symbol after the amount, a space between | sourced | SI Brochure 9th ed. 5.4.3: "The numerical value always precedes the unit and a space is always used to separate the unit from the number"; NIST SP 811 7.2 |
| TW2 | A space before `%` too | sourced | SI Brochure 9th ed. 5.4.7: "a space separates the number and the symbol %"; NIST SP 811 7.10.2; CLDR `fr` and `de` write it (U+00A0), `en` does not |
| TW3 | No space before the plane-angle degree, minute, second | sourced, unused | SI Brochure 9th ed. 5.4.3 and NIST SP 811 7.2: no space before °, ′, ″ of plane angle; no angle symbol in the vocabulary yet |
| TW4 | One unit per value: compound amounts are read, never written | sourced | SI Brochure 9th ed. 5.4.3: "In any expression, only one unit is used", time and plane angle in non-SI units excepted; NIST SP 811 7.3 |
| TW5 | The decimal marker: `.` or `,` by the codec | sourced | CGPM 2003 Resolution 10: "the point on the line or the comma on the line"; SI Brochure 9th ed. 5.4.4: the one "customary in the language and context"; CLDR 49 `decimal` |
| TW6 | A zero before the decimal marker below one (`0.5`) | sourced | SI Brochure 9th ed. 5.4.4: "If the number is between +1 and −1, then the decimal marker is always preceded by a zero"; NIST SP 811 10.5.2 |
| TW7 | Integer digits grouped in threes by the codec's mark | sourced | SI Brochure 9th ed. 5.4.4 groups by a space ("Neither dots nor commas are ever inserted in the spaces between groups"): `si` (U+2009) and `fr` (U+202F); CLDR 49 `group` for the locale codecs `en` U+002C, `de` U+002E, `ch` U+0027; each codec states which source it follows |
| TW8 | Decimal digits never grouped | decision | SI Brochure 9th ed. 5.4.4 groups decimals too (`43 279.168 29`) but grouping "is a matter of choice": `si` groups the integer digits and not the decimals (`0.833344`) |
| TW9 | Four-digit integers grouped like longer ones | decision | SI Brochure 9th ed. 5.4.4: "when there are only four digits before or after the decimal marker, it is customary not to use a space to isolate a single digit"; CLDR groups four digits (`1,234`); no case shows a four-digit integer under `si` |
| TW10 | Indian grouping: three, then twos (`12,34,567`) | sourced | UTS #35 Part 3, primary and secondary grouping sizes; CLDR 49 `en-IN` pattern `#,##,##0.###` |
| TW11 | Products of symbols by the half-high dot `·` | sourced | NIST SP 811 6.1.5, which prefers the dot to the space |
| TW12 | At most one solidus; several symbols after it in parentheses | sourced | NIST SP 811 6.1.6 |
| TW13 | A prefixed symbol is one symbol: its exponent applies to the prefix too (`km^2` is `(km)^2`) | sourced | NIST SP 811 6.2.3 |
| TW14 | Exponents written `^n` | decision | NIST writes superscripts; `^` is a plain-text convention no source read states |
| TW15 | Symbols in their case, unchanged in the plural | sourced | NIST SP 811 6.1.2, 6.1.3 |
| TW16 | The micro prefix written as declared (`µ` or `μ`) | decision | NIST SP 811 10.2 names μ; which code point to write is not settled by it |
| TW17 | A unit before the amount (`€ 5`), by option | sourced | CLDR 49 currency patterns place the symbol before the amount: `en` `¤#,##0.00`, `de-CH` `¤ #,##0.00`; for SI units SI Brochure 9th ed. 5.4.3 puts it after: an option for currencies |
| TW18 | Negatives with `-`, or in parentheses by option | sourced | CLDR 49 `minusSign` U+002D; accounting patterns `(¤#,##0.00)` (`en`, `en-IN`, `fr`): the whole text in parentheses |
| TW19 | No space between amount and unit, by option (`tight`) | **deviates** | NIST SP 811 7.2; kept as an option for typographic conventions that omit it |
| TW20 | Exact, or rounded as stated: a codec's `write` is `fraction` or a precision and mode, no default (D79); mode `unnecessary` refuses rounding, `inexact` | decision | the specification's principle for values, applied to writing; D11 for why no refusing choice |
| TW21 | What a codec writes, it reads back, and writes again the same (fixed points) | decision | units-golden principle; becomes a property of the oracle |
| TW22 | Compact unit: the largest prefix keeping the amount at least one, of the amount as written | decision | units-golden principle |
| TW23 | Composed units from symbols, the plainest; never a negative power of a prefix | decision | units-golden principle; NIST 6.1.6 for the solidus |
| TW24 | Amounts with no finite decimal written as fractions (`1/60 h`, `125/36 m·s^-1`), with `write: "fraction"` | decision | no source read |
| TW25 | A writer refuses a text longer than the codec reads | decision | units-golden principle |

### Reading

A reading is a set of flags (`lenient`, `strict`, or flags over `lenient`); a codec always reads what it writes.

| Id | Rule (flag) | Status | Source |
| --- | --- | --- | --- |
| TR1 | `scientific`: `5e10`, `5E-2` | sourced | CLDR 49 `exponential` `E` |
| TR2 | `timesTen`: `1.5×10^3`, `1.5×10³` | sourced | SI Brochure 9th ed. 5.4.6: "When multiplying numbers only the multiplication sign × should be used"; NIST SP 811 10.5.4 prefers the half-high dot with a decimal comma, which the Brochure rules out |
| TR3 | `plus`: a leading `+` | sourced | CLDR 49 `plusSign` |
| TR4 | `unicodeMinus`: U+2212 as a minus | decision | the Unicode MINUS SIGN; CLDR 49 writes U+002D |
| TR5 | `bareFraction`: `.5` | decision | read although NIST SP 811 10.5.2 writes `0.5` |
| TR6 | `trailingPoint`: `5.` (in no reading) | decision | |
| TR7 | `leadingZeros`: `007` | decision | |
| TR8 | `extraSpace`: spaces around, and repeated between amount and unit | decision | |
| TR9 | `attachedUnit`: `5m` where the codec writes `5 m` | decision | read although NIST SP 811 7.2 writes the space |
| TR10 | `lookalikes`: any space for a space group mark, `’` for `'`, `–` as a minus | decision | UCD 18.0: U+2009, U+202F and U+00A0 decompose to U+0020 (`<compat>`, `<noBreak>`), the source for any space reading as a space group mark; `’` for `'` and `–` as a minus have none |
| TR11 | `ungrouped`: integer digits without group marks | decision | NIST SP 811 10.5.3 itself allows four digits ungrouped |
| TR12 | `unitless`: an amount alone is dimensionless | sourced | SI Brochure 9th ed. 5.4.7: "values of quantities with the unit one can be expressed simply as numbers" |
| TR13 | `unitBefore`: a unit before the amount where the codec writes it after | decision | |
| TR14 | `parentheses`: `(5 m)`, `(5) m` | decision | CLDR 49 accounting patterns write `(5 m)` (TW18); `(5) m` has no source |
| TR15 | `anyCase`: units in any case; refused where symbols differ only by case | **deviates** | NIST SP 811 6.1.2: case is significant; kept as an option, refused for the SI vocabulary |
| TR16 | `compound`: `1 h 30 min`, units decreasing, each later part less than one of the unit before, a sign only in front | sourced | NIST SP 811 7.3 excepts time intervals and plane angles; units-golden also reads `5 ft 10 in`, `1 km 200 m` (decision) |
| TR17 | `fractions`: `1/3 h`, `1 1/2 h`, `½ h`, `1½ h` | decision | UCD 18.0 gives each vulgar fraction its value (`½` U+00BD `1/2`); which forms are read (`1 1/2 h`, `1½ h`) has no source |
| TR18 | `spaceProduct`: a space between symbols as their product | sourced | NIST SP 811 6.1.5: "a halfhigh (that is, centered) dot or a space" |
| TR19 | `excessDecimals`: keep, reject or round decimals past the precision | decision | |
| TR20 | `maximumExponent`, `maximumLength`: bounds read | decision | the specification's range (D47) for exponents |
| TR21 | The micro sign U+00B5 and the Greek mu U+03BC read alike | sourced | UCD 18.0: U+00B5 MICRO SIGN decomposes to U+03BC GREEK SMALL LETTER MU (`<compat>`) |
| TR22 | Digits other than ASCII refused (`٥ m`) | decision | CLDR numbering systems: only `latn` is read |
| TR23 | No ambiguity resolved by guessing (`1,234 km` refused where no digits are grouped; `m 5 km` refused) | decision | units-golden principle |
| TR24 | A unit alone, with no amount, refused | sourced | NIST SP 811 7.8: unit symbols are not used without a number |

### Vocabularies and values

| Id | Rule | Status | Source |
| --- | --- | --- | --- |
| TV1 | A symbol names one unit; symbols and names hold no space, invisible character or reserved character, and are never read as a number | sourced | UCD 18.0 general categories: invisible characters are Cc and Cf (U+200B ZERO WIDTH SPACE and U+202E RIGHT-TO-LEFT OVERRIDE are Cf) |
| TV2 | A factor is a positive exact number within 65,536 bits; powers of ten `\|n\| ≤ 16384` | decision | units-golden; the specification's range differs (D47) and is to reconcile |
| TV3 | Two vocabularies merge alike in either order, or the merge is refused | decision | units-golden principle |
| TV4 | When several symbols name one unit, the first declared is written | decision | |
| TV5 | A reading's value: the dimension in normal form and the exact value in the base unit | sourced | the specification's own value model (spec/vocabulary, the oracle) |
| TV6 | Symbols and unit names are not mixed: vocabularies hold symbols | sourced | NIST SP 811 6.1.7 |

## Findings so far

- **Refusals have no reason.** units-golden writes a refusal as `null`; the specification names every refusal
  (`division-by-zero`, `out-of-range`, …). The fold (step 7) needs a reason for each: `unreadable`, `ambiguous`,
  `out-of-range`, … to decide in step 3.
- **TW8**: the `si` codec groups integer digits but not decimals; the SI Brochure groups both, as a matter of
  choice. To decide (step 3): `si` groups decimals too (an outcome change, step 6), or states that it does not.
- **TW9**: no case writes a four-digit integer under a space-grouping codec; NIST allows both forms.
- **TR2**: settled: the SI Brochure (5.4.6) multiplies numbers by `×` only, whatever the decimal marker.
- **Locale group marks**: `en`, `de`, `ch` group with marks the SI Brochure forbids between groups; they follow CLDR.
  A codec is a locale's convention or the SI's, and says which.
- **Grouped decimals not read**: the readings refuse `1 234,567 8 m`, the SI Brochure's own way of writing numbers
  (`43 279.168 29`): with TW8, step 3 decides whether a codec following the Brochure reads them.
- **Compound decimals**: `1.5 h 30 min` is read as 2 h; decimals are read in any part, not only the last.
- **White space**: the readings accept the tab (category Cc) as a space; the set read as white space is undecided.
- **Parenthesised denominators**: no units-golden case has one (`kg/(s^3·A)`), although NIST SP 811 6.1.6 writes it
  and the libraries read it; cases to add in step 6.
- **TV2**: units-golden bounds factors at 65,536 bits, the specification's range at adjusted exponents ±9999 (D47).

## Log

- 2026-12-06: plan chosen (standard first); step 1 done: 55 rules, 20 sourced, 3 deviating (TW8, TW19, TR15), 32 decisions; sources
  read: NIST SP 811 chapters 6, 7, 10; CLDR 49; UTS #35 Part 3.
- 2026-12-06: sources completed before step 2: SI Brochure 5.4.3–5.4.7 and CGPM 2003 Resolution 10, UCD 18.0.0, CLDR
  49 currency and accounting patterns; the inventory now 25 sourced, 2 deviating (TW19, TR15), 28 decisions; TR2
  settled by the Brochure (× only); the Brochure prevails where it and NIST SP 811 differ.

- 2026-12-06: step 2 drafted: text.md with the 55 rules and the reading grammar; the behaviour the cases leave open
  probed on a library and recorded as decisions or findings (grouped decimals not read, compound decimals in any
  part, the tab read as white space, parenthesised denominators read but in no case); cairn coverage edges between
  text.md and this plan (a removed link planted and caught), and from `QuantitySpec/Text*.lean` to text.md.

- 2026-12-07: step 3 begun with vocabularies (D62): op `declare`, 31 cases (8 vocabularies, 23 malformed), the TypeScript
  library agreeing with all; TV1, TV2 and TV4 decided.
- 2026-12-07: TV3 decided (D63): op `merge`, 19 cases stated in both orders, the property `merges-commute`; the
  TypeScript library agreeing with all.
- 2026-12-07: codec options (D64): validity derived by the oracle and checked against the codecs; 23 invalid
  codecs, one per rule, and 2 valid ones in the round trips; the TypeScript library makes and refuses exactly these.
- 2026-12-07: compact (D65): the oracle wrote D14's steps of 10³ (`Mm`, undeclared) against TW22; TW22 governs, and
  the property texts-reread holds every expected text to read back; `write` joins the quantity-ts profile.
- 2026-12-07: reading (D66): op `read` and the oracle's reader, every parse kept with its flags; a refusal names the
  reading it needs or a structural reason (TR25); the units-golden decode texts folded in, its 272 disagreements
  settled: grammar gains (`-m 5`, `5 1/m`), three ambiguities refused (`0,500`, `1 0/3`, `m2`), one dataset error
  (`5·10^3`), one bound stated by the dataset (1000).
- 2026-12-08: step 7, writing: op `encode`, the specification's writer (QuantitySpec/Write.lean, TW1 to TW25); the
  units-golden encode cases folded in, all agreeing but nine `compact` choices of `dm` and `Gal`, which its
  vocabulary lacks; negative powers compose (`h^-1`, D67); encodings-reread holds TW21 on every written text.
- 2026-12-09: D79, after two expert panels and an audit: a codec states its `write` (`fraction` or a precision), no
  default; `fractions` and `precision` withdrawn; rounding mode `unnecessary` with the reason `inexact`; the
  units-golden encode cases written `fraction` (274 refusals became fractions, 12 `out-of-range`).
<!-- reviewed at spec 0.11.0, content c1ec38f4a13bfddd -->
