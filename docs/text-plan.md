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
| 2 | Normative description: `docs/text.md` and a grammar, one section per rule, the rule identifiers below | to do | |
| 3 | Decisions: each open decision below recorded in docs/decisions.md, each deviation kept or corrected | to do | |
| 4 | Oracle: a reader and a writer derived from the description (QuantitySpec), with properties: what it writes it reads back to the value; it reads or refuses by a named reason | to do | |
| 5 | Anchors: texts and readings quoted from the sources (NIST SP 811 examples, CLDR patterns) | to do | |
| 6 | Triage: the units-golden text cases against the oracle; each disagreement settled by the description and its sources | to do | |
| 7 | Fold: the text cases in the suites (0.8.0), refusal reasons named, levels for the optional readings | to do | |
| 8 | Libraries: both run the text cases from their profile suite and drop units-golden; units-golden archived | to do | |

## Sources read

- **NIST SP 811** (2008), Guide for the Use of the International System of Units: chapters 6, 7 and 10, read
  2026-12-06 at nist.gov.
- **Unicode CLDR 49** number data (cldr-json 49.0.0) for `en`, `fr`, `de`, `de-CH`, `en-IN`, read 2026-12-06; and
  **UTS #35 Part 3** (Numbers), the grouping sizes.
- Not yet read: the SI Brochure, 9th edition, section 5.4 (its PDF could not be extracted; to read before step 2), and
  the Unicode Character Database for the micro sign and the vulgar fractions.

## Inventory

Status: **sourced** (the rule follows its source), **deviates** (a codec or reading departs from its source: kept as
an option, or to correct), **decision** (no source settles it; to record in docs/decisions.md). A reading that
accepts more than a source writes is not a deviation: sources say how to write, readings say what else is accepted.

### Writing

| Id | Rule | Status | Source |
| --- | --- | --- | --- |
| TW1 | The unit symbol after the amount, a space between | sourced | NIST SP 811 7.2: "the unit symbol is placed after the numerical value and a space is left between the numerical value and the unit symbol" |
| TW2 | A space before `%` too | sourced | NIST SP 811 7.10.2: "a space is left between the symbol % and the number by which it is multiplied"; CLDR `fr` and `de` write it (U+00A0), `en` does not |
| TW3 | No space before the plane-angle degree, minute, second | sourced, unused | NIST SP 811 7.2; no angle symbol in the vocabulary yet |
| TW4 | One unit per value: compound amounts are read, never written | sourced | NIST SP 811 7.3: "The value of a quantity is expressed using no more than one unit", time intervals and plane angles excepted |
| TW5 | The decimal marker: `.` or `,` by the codec | sourced | NIST SP 811 10.5.2; CLDR 49 `decimal` |
| TW6 | A zero before the decimal marker below one (`0.5`) | sourced | NIST SP 811 10.5.2: "For numbers less than one, a zero is written before the decimal marker" |
| TW7 | Integer digits grouped in threes by the codec's mark | sourced | NIST SP 811 10.5.3; CLDR 49 `group`: `en` U+002C, `fr` U+202F, `de` U+002E, `de-CH` U+0027; `si` the thin space U+2009 (NIST: "a thin, fixed space") |
| TW8 | Decimal digits never grouped | **deviates** | NIST SP 811 10.5.3 groups "counting from the decimal marker towards the left and right": `si` writes `0.833344`, NIST `0.833 344` |
| TW9 | Four-digit integers grouped like longer ones | decision | NIST SP 811 10.5.3 allows `8012` or `8 012`; CLDR groups four digits; no case shows a four-digit integer under `si` |
| TW10 | Indian grouping: three, then twos (`12,34,567`) | sourced | UTS #35 Part 3, primary and secondary grouping sizes; CLDR 49 `en-IN` pattern `#,##,##0.###` |
| TW11 | Products of symbols by the half-high dot `·` | sourced | NIST SP 811 6.1.5, which prefers the dot to the space |
| TW12 | At most one solidus; several symbols after it in parentheses | sourced | NIST SP 811 6.1.6 |
| TW13 | A prefixed symbol is one symbol: its exponent applies to the prefix too (`km^2` is `(km)^2`) | sourced | NIST SP 811 6.2.3 |
| TW14 | Exponents written `^n` | decision | NIST writes superscripts; `^` is a plain-text convention no source read states |
| TW15 | Symbols in their case, unchanged in the plural | sourced | NIST SP 811 6.1.2, 6.1.3 |
| TW16 | The micro prefix written as declared (`µ` or `μ`) | decision | NIST SP 811 10.2 names μ; which code point to write is not settled by it |
| TW17 | A unit before the amount (`€ 5`), by option | decision | NIST SP 811 7.2 puts the unit after; before is a currency convention (CLDR currency patterns, not yet read) |
| TW18 | Negatives with `-`, or in parentheses by option | decision | NIST does not address the minus sign; CLDR 49 `minusSign` U+002D; parentheses are CLDR accounting patterns (not yet read) |
| TW19 | No space between amount and unit, by option (`tight`) | **deviates** | NIST SP 811 7.2; kept as an option for typographic conventions that omit it |
| TW20 | Exact or refused: rounding only by an explicit precision and mode | decision | the specification's principle for values, applied to writing |
| TW21 | What a codec writes, it reads back, and writes again the same (fixed points) | decision | units-golden principle; becomes a property of the oracle |
| TW22 | Compact unit: the largest prefix keeping the amount at least one, of the amount as written | decision | units-golden principle |
| TW23 | Composed units from symbols, the plainest; never a negative power of a prefix | decision | units-golden principle; NIST 6.1.6 for the solidus |
| TW24 | Amounts with no finite decimal written as fractions (`1/60 h`), by option | decision | no source read |
| TW25 | A writer refuses a text longer than the codec reads | decision | units-golden principle |

### Reading

A reading is a set of flags (`lenient`, `strict`, or flags over `lenient`); a codec always reads what it writes.

| Id | Rule (flag) | Status | Source |
| --- | --- | --- | --- |
| TR1 | `scientific`: `5e10`, `5E-2` | sourced | CLDR 49 `exponential` `E` |
| TR2 | `timesTen`: `1.5×10^3`, `1.5×10³` | sourced | NIST SP 811 10.5.4: the cross `×` with the dot decimal marker; with the comma, NIST prefers the half-high dot, which no reading accepts yet (decision) |
| TR3 | `plus`: a leading `+` | sourced | CLDR 49 `plusSign` |
| TR4 | `unicodeMinus`: U+2212 as a minus | decision | the Unicode MINUS SIGN; CLDR 49 writes U+002D |
| TR5 | `bareFraction`: `.5` | decision | read although NIST SP 811 10.5.2 writes `0.5` |
| TR6 | `trailingPoint`: `5.` (in no reading) | decision | |
| TR7 | `leadingZeros`: `007` | decision | |
| TR8 | `extraSpace`: spaces around, and repeated between amount and unit | decision | |
| TR9 | `attachedUnit`: `5m` where the codec writes `5 m` | decision | read although NIST SP 811 7.2 writes the space |
| TR10 | `lookalikes`: any space for a space group mark, `’` for `'`, `–` as a minus | decision | |
| TR11 | `ungrouped`: integer digits without group marks | decision | NIST SP 811 10.5.3 itself allows four digits ungrouped |
| TR12 | `unitless`: an amount alone is dimensionless | decision | |
| TR13 | `unitBefore`: a unit before the amount where the codec writes it after | decision | |
| TR14 | `parentheses`: `(5 m)`, `(5) m` | decision | with TW18 |
| TR15 | `anyCase`: units in any case; refused where symbols differ only by case | **deviates** | NIST SP 811 6.1.2: case is significant; kept as an option, refused for the SI vocabulary |
| TR16 | `compound`: `1 h 30 min`, units decreasing, each later part less than one of the unit before, a sign only in front | sourced | NIST SP 811 7.3 excepts time intervals and plane angles; units-golden also reads `5 ft 10 in`, `1 km 200 m` (decision) |
| TR17 | `fractions`: `1/3 h`, `1 1/2 h`, `½ h`, `1½ h` | decision | the vulgar fractions' values from the Unicode Character Database (not yet read) |
| TR18 | `spaceProduct`: a space between symbols as their product | sourced | NIST SP 811 6.1.5: "a halfhigh (that is, centered) dot or a space" |
| TR19 | `excessDecimals`: keep, reject or round decimals past the precision | decision | |
| TR20 | `maximumExponent`, `maximumLength`: bounds read | decision | the specification's range (D47) for exponents |
| TR21 | The micro sign U+00B5 and the Greek mu U+03BC read alike | decision | NIST SP 811 10.2 names μ; the Unicode compatibility mapping (not yet read) |
| TR22 | Digits other than ASCII refused (`٥ m`) | decision | CLDR numbering systems: only `latn` is read |
| TR23 | No ambiguity resolved by guessing (`1,234 km` refused where no digits are grouped; `m 5 km` refused) | decision | units-golden principle |
| TR24 | A unit alone, with no amount, refused | sourced | NIST SP 811 7.8: unit symbols are not used without a number |

### Vocabularies and values

| Id | Rule | Status | Source |
| --- | --- | --- | --- |
| TV1 | A symbol names one unit; symbols and names hold no space, invisible character or reserved character, and are never read as a number | decision | invisible characters by Unicode general category (Cc, Cf; not yet read) |
| TV2 | A factor is a positive exact number within 65,536 bits; powers of ten `\|n\| ≤ 16384` | decision | units-golden; the specification's range differs (D47) and is to reconcile |
| TV3 | Two vocabularies merge alike in either order, or the merge is refused | decision | units-golden principle |
| TV4 | When several symbols name one unit, the first declared is written | decision | |
| TV5 | A reading's value: the dimension in normal form and the exact value in the base unit | sourced | the specification's own value model (spec/vocabulary, the oracle) |
| TV6 | Symbols and unit names are not mixed: vocabularies hold symbols | sourced | NIST SP 811 6.1.7 |

## Findings so far

- **Refusals have no reason.** units-golden writes a refusal as `null`; the specification names every refusal
  (`division-by-zero`, `out-of-range`, …). The fold (step 7) needs a reason for each: `unreadable`, `ambiguous`,
  `out-of-range`, … to decide in step 3.
- **TW8**: the `si` codec does not group decimals; NIST groups them. Either `si` changes its writing (an outcome
  change, recorded in step 6) or the codec is renamed for what it does.
- **TW9**: no case writes a four-digit integer under a space-grouping codec; NIST allows both forms.
- **TR2**: with a decimal comma NIST prefers the half-high dot for multiplying numbers; no reading accepts
  `1,5·10^3`.
- **TV2**: units-golden bounds factors at 65,536 bits, the specification's range at adjusted exponents ±9999 (D47).

## Log

- 2026-12-06: plan chosen (standard first); step 1 done: 55 rules, 20 sourced, 3 deviating (TW8, TW19, TR15), 32 decisions; sources
  read: NIST SP 811 chapters 6, 7, 10; CLDR 49; UTS #35 Part 3.

<!-- reviewed at spec 0.7.1, content 02723a572ec3762b -->
