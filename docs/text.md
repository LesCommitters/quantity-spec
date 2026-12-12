# Text: reading and writing quantities

How a quantity is written as text and read back: `5 m`, `1 234,5 km`, `(12.50) €`, `km/h 90`, `1 h 30 min`, `½ h`.
This document is normative. Each rule has an identifier (TW: writing, TR: reading, TV: vocabularies and values), its
statement, and either its **source**, quoted, or **decision**: no source settles it, and the rule states the
convention this specification holds, to be recorded in [decisions.md](decisions.md) (plan: [text-plan.md](text-plan.md),
step 3). Where a source and a codec differ, the rule says so (**deviation**).

The words MUST, MUST NOT and MAY are used as in RFC 2119.

## 1. Sources and precedence

1. The **SI Brochure**, 9th edition (BIPM, 2019, updated 2026), section 5.4, and the CGPM resolutions it cites.
2. **NIST SP 811** (2008), chapters 6, 7 and 10, where the Brochure is silent. Where they differ, the Brochure, the
   international text, prevails (TR2).
3. **Unicode CLDR 49** for a locale's conventions (decimal and group marks, currency and accounting patterns), and
   **UTS #35 Part 3** for digit grouping. A codec named for a locale follows CLDR; the `si` codec follows the
   Brochure.
4. The **Unicode Character Database 18.0** for characters: decompositions, general categories, numeric values.

The editions and the dates they were read are in [text-plan.md](text-plan.md), Sources read.

## 2. Codecs

A **codec** is a notation (how a quantity is written) and a reading (what is read besides what is written). Its
options override the defaults of [spec/options.json](../spec/options.json); 31 named codecs are in
[spec/codecs.json](../spec/codecs.json), vendored, and 25 more, 23 of them invalid, one per option rule (D64), in
[spec/codec-rules.json](../spec/codec-rules.json), each with the features it needs
([spec/features.json](../spec/features.json)).

| Option | Values | Rules |
| --- | --- | --- |
| `decimal` | `.` `,` | TW5 |
| `group` | `""`, U+0020, U+00A0, U+202F, U+2009, `.`, `,`, `'`, `’` | TW7 |
| `grouping` | `thousands`, `indian` | TW7, TW10 |
| `space` | `""`, U+0020, U+00A0, U+202F | TW1, TW19 |
| `position` | `after`, `before` | TW1, TW17 |
| `negative` | `minus`, `parentheses` | TW18 |
| `write` | `fraction`, or a precision `{ scale, mode, minimum? }` or `{ significant, mode }` (D77), or one per dimension keyed like `unit` with `*` for the others (D54); none stated: the notation only reads | TW20, TW24, D79 |
| `unit` | `base` (the default), `compact`, `{ dimension: symbol or [symbols] }` | TW22, TW23, D73, D78 |
| `read` | `lenient`, `strict`, or flags over `lenient` | TR1 to TR24 |

**A codec reads what it writes**: a unit before the amount if it writes one there, negatives in parentheses if it
writes them so, fractions if it writes them, whatever its reading's flags (decision).

A codec is **valid** when its options are consistent: `compact` with a precision coarser than whole units is not
(TW22), a preferred unit starting like a number is not (TW23), a `write` per dimension without `*` is not (D79), an
option the notation has not is not, as an unknown reading is not (`fractions` and `precision` among them, withdrawn
for `write`: D80), and a reading in any case is not for a vocabulary whose symbols differ only by case (TR15). An invalid codec is refused when it is made. A codec stating no `write` reads, and is the
merge's identity in that (D68), but writes nothing (D79).

## 3. Values

**TV5.** A text read is a value: its dimension in normal form and its exact value in that dimension's base unit,
an integer or a reduced fraction (`90 km/h` is dimension `m·s^-1`, value `25`; `1/3 h` is `s`, `1200`). Two
readings agree when dimensions and values are equal; the unit a reader keeps is not compared. Source: the
specification's value model ([spec/vocabulary](../spec/vocabulary), the oracle).

## 4. Writing

A writer writes a value held in a unit (the encode cases give it as the text the `plain` codec reads), or refuses.

**TW1. Unit after, a space between.** The unit symbol follows the amount, separated by the codec's `space`
(default U+0020). Source: SI Brochure 5.4.3, "The numerical value always precedes the unit and a space is always
used to separate the unit from the number".

**TW2. Percent.** `%` takes the space too: `5 %`. Source: SI Brochure 5.4.7, "a space separates the number and the
symbol %".

**TW3. Plane angles.** No space before `°`, `′`, `″` of plane angle. Source: SI Brochure 5.4.3. No vocabulary of
this specification declares them yet; a writer MUST apply the rule when one does.

**TW4. One unit.** A value is written with one unit; compound amounts are read (TR16), never written. Source: SI
Brochure 5.4.3, "In any expression, only one unit is used".

**TW5. Decimal marker.** The codec's `decimal`, `.` or `,`. Source: CGPM 2003 Resolution 10, "the point on the line
or the comma on the line"; the Brochure 5.4.4, the one "customary in the language and context concerned".

**TW6. Zero before the marker.** An amount between −1 and 1 has a zero before the decimal marker: `0.5`, `-0.234`.
Source: SI Brochure 5.4.4, "If the number is between +1 and −1, then the decimal marker is always preceded by a
zero".

**TW7. Grouping.** With a `group` mark, the integer digits are grouped from the decimal marker leftwards, in threes
(`thousands`) or by TW10 (`indian`): `1 234 567`. Sources: SI Brochure 5.4.4 groups by a space, "Neither dots nor
commas are ever inserted in the spaces between groups" (`si`: U+2009, `fr`: U+202F); CLDR 49 for the locale codecs
(`en` `,`, `de` `.`, `ch` `'`).

**TW8. Decimal digits.** Decimal digits are not grouped: `0.833344`. **Decision**: the Brochure groups them too
(`43 279.168 29`), as "a matter of choice"; this specification's writers do not, and its readers do not read
grouped decimals (TR11). Open in step 3: whether a codec following the Brochure groups and reads them.

**TW9. Four digits.** A four-digit integer is grouped like longer ones: `1 234`. **Decision**: CLDR groups four
digits; the Brochure 5.4.4 says that with four digits "it is customary not to use a space to isolate a single
digit". Open in step 3 for the space-grouping codecs.

**TW10. Indian grouping.** Three digits, then twos: `12,34,567`. Source: UTS #35 Part 3, the primary (3) and
secondary (2) grouping sizes; CLDR 49 `en-IN`, pattern `#,##,##0.###`.

**TW11. Products of symbols.** By the half-high dot U+00B7: `kg·m`. Source: NIST SP 811 6.1.5, "indicated by means
of either a halfhigh (that is, centered) dot or a space", the dot preferred.

**TW12. Quotients.** At most one solidus; a denominator of several symbols in parentheses, or negative exponents.
Source: NIST SP 811 6.1.6, "the solidus must not be repeated on the same line unless parentheses are used".

**TW13. Prefixed symbols.** A prefixed symbol is one symbol: its exponent applies to the prefix (`km^2` is
`(km)^2`). Source: NIST SP 811 6.2.3.

**TW14. Exponents.** Written `^n`, `n` a nonzero integer other than 1, a minus as U+002D: `m^2`, `s^-1`.
**Decision**: the sources write superscripts; `^` is the plain-text form, read back by every reading.

**TW15. Case and plural.** Symbols are written as declared, in their case, unchanged in the plural. Source: NIST SP
811 6.1.2, 6.1.3.

**TW16. Micro.** The micro prefix is written as the vocabulary declares it (`µ` U+00B5 or `μ` U+03BC).
**Decision**: the sources name μ; both spellings read alike (TR21), and the declared one is written.

**TW17. Unit before.** With `position: "before"`, the unit precedes the amount, separated by `space`: `€ 5`,
`km/h 90`. Source: CLDR 49 currency patterns (`en` `¤#,##0.00`, `de-CH` `¤ #,##0.00`); for units of the SI, TW1.

**TW18. Negatives.** With `negative: "minus"`, a U+002D before the whole text: `-5 m`, and with the unit before,
`-km/h 5`. With `negative: "parentheses"`, the whole text in parentheses: `(5 m)`, `(km/h 5)`. Sources: CLDR 49
`minusSign` U+002D, and a negative pattern defaulting to the minus before the positive one (UTS #35 Part 3);
accounting patterns `(¤#,##0.00)`.

**TW19. No space.** With `space: ""`, nothing between amount and unit: `5m`. **Deviation** from TW1, kept as an
option for typographic conventions that omit the space.

**TW20. Exact, or rounded as stated.** A codec states how it writes (D79): exactly (`write: "fraction"`, TW24), or
rounded by a precision: `scale` decimals (negative: tens, hundreds), by `mode`, keeping at least `minimum` decimals;
trailing zeros are written up to `scale` (`0.50` with `scale: 2`). Or `significant` digits of the amount in the unit
written (D77): `12300 m`, `0.0123 m`, `1.50 m` at three, a carry dropping a decimal (`9.996 m` is `10.0 m`), zero at
`significant − 1` decimals. The mode `unnecessary` rounds nothing: an amount it would change is refused, `inexact`
(`0.125 m` at `scale: 2`). One per dimension, keyed like `unit`, `*` for every dimension not named. **Decision**:
the specification's rule for values, applied to writing; no writing refuses a value for having no finite decimal.

**TW21. Fixed points.** A writer writes only what its codec's reader reads back to the same value, and that text
written again is the same text. **Decision**: a property of every writer, and of the oracle (step 4). A value with no
such text is refused, `unreadable` (D69): `m^25` for `5 m^2` with the unit before and no space, an amount alone where
the codec reads none.

**TW22. Unit chosen.** A function of the value alone (D78): with `"base"`, the default, the dimension's base
unit; with `"compact"`, among the vocabulary's declared symbols of the dimension whose factor is a power of ten,
the largest keeping the amount at least one, judged on the amount as written (rounded: `999.6 m` to no decimals is
`1 km`), the base unit when no declared symbol keeps it so (`3 km^2` is `300 ha`); with a precision coarser than
whole units, `compact` is an invalid codec. A value rounded to zero is written in the base unit. A factor named by
several symbols is written by the one that writes its unit (D62); the base unit by its symbol, else the dimension's
normal form (TW23). A dimension with no symbol: the base unit's plainest composition (TW23) takes one prefix, in its
numerator, among the units of its numerator's symbol, and the unit is written by its own plainest composition (NIST SP
811 6.2.5: "10 MV/m is often considered preferable" to `10 kV/mm`; `60 km/min` is `1 km/s`). The same rule for the
operations `compact` and `write` (D65). A list of symbols for a dimension is a ladder (D73): the largest listed unit
keeping the amount at least one, judged on the amount as written as for `compact`, the smallest listed when none does,
zero in the base unit when listed (`{ m: ["mm", "m", "km"] }`: `999 mm`, `1 m`, `2.5 km`); a list empty, naming a
unit twice, or naming a unit of another dimension is an invalid codec. **Decision**.

**TW23. Composed units.** A unit with no declared symbol is written composed of declared symbols, the plainest
(`km/h^2`, `mol/L`), else in the base unit's normal form (`m·s^-2`; a coherent unit always), else refused. Composed of
the symbols that write units (D62): a power `a^i` (`km^2`) of a symbol of one base dimension, or `a^i/b^k`, `a^i·b^j`
(`1 ≤ i, |j| ≤ 3`), `a` a symbol of a dimension (at the first power when of several base dimensions), `b` of one base
dimension at a positive power, another than `a`'s: `V/m`, `J/kg`, `Wh/m`, `kW·m^3`; never `N/J`, `m/mL`, `kN^3/L`,
`EUR/%^3`. The plainest: the fewest symbols that are not coherent (`kW·m^3`, not `MW·L`), then the smallest `i + |j|`,
then no prefix in the denominator (NIST SP 811 6.2.5: `MV/m`, not `V/µm`), then the most symbols of base units, then
the first declared. The SI Brochure (2.3.4, table 6) and NIST SP 811 rank no composition and restrict no denominator:
the restriction follows table 6, whose denominators are base units, and the order is the specification's (D65). A power-of-ten unit is never
written as a negative power of a prefix (`mm^-2`); a symbol of one base dimension whose factor is no power of ten
composes at a negative power too (`h^-1`, `min^-2`), ranked as every composition (D67). A preferred unit (`{ "m·s^-1": "km/h" }`) MUST NOT start like a
number (`1/s`). **Decision**; TW11 and TW12 for the composition.

**TW24. Fractions.** With `write: "fraction"`, an amount with a finite decimal is written as a decimal; one with none
as an improper fraction of integers, reduced, ungrouped: `1250/1143 m^-3`, `-1250/1143 m^-3`, `1234567/60 min`,
`125/36 m·s^-1` (12.5 km/h in the base unit). **Decision**.

**TW25. Length.** A writer refuses a text longer than its codec's `maximumLength` (TR20). **Decision**.

## 5. Reading

A reading is a set of flags: `lenient` (the default), `strict`, or flags overriding `lenient`
([spec/options.json](../spec/options.json)). A text is read to a value (TV5) or refused; nothing is guessed.

### 5.1 Grammar

The grammar below is in the EBNF notation of the W3C XML specification (section 6). It reads a text under a codec;
a production marked *(flag)* is part of the grammar only when the reading sets that flag, and *(codec)* names a
codec option. `DIGIT` is U+0030 to U+0039; `DECIMAL` and `GROUP` are the codec's marks; `SPACE` is the codec's
`space`. The grammar admits a text; the rules after it decide what an admitted text means, and refuse some.

```ebnf
text          ::= WS* body WS*                                   /* WS* only with extraSpace (TR8) */
body          ::= quantity | compound | "(" quantity ")"         /* "(" … ")": parentheses (TR14) or negative = parentheses */
quantity      ::= amount ( gap unit )?                           /* no unit: unitless (TR12) */
                | sign? unit gap amount                          /* unitBefore (TR13), or position = before; gap "" after a letter only with space = "" */
compound      ::= amount gap unit ( WS+ magnitude gap unit )+    /* compound (TR16) */
gap           ::= SPACE | WS+ | ""                               /* WS+ with extraSpace; "" with attachedUnit (TR9) or space = "" */
amount        ::= sign? magnitude | "(" magnitude ")"            /* "(" magnitude ")" then a unit: TR14 */
sign          ::= "-" | "+" | "−" | "–"                          /* + plus (TR3); − U+2212 unicodeMinus (TR4); – U+2013 lookalikes (TR10) */
magnitude     ::= number exponent? | fraction
number        ::= integer ( DECIMAL DIGIT+ )?
                | DECIMAL DIGIT+                                 /* bareFraction (TR5) */
                | integer DECIMAL                                /* trailingPoint (TR6) */
integer       ::= DIGIT+ | grouped                               /* DIGIT+ of more than three digits where the codec groups: ungrouped (TR11) */
grouped       ::= NZDIGIT DIGIT? DIGIT? ( GROUP DIGIT DIGIT DIGIT )+                   /* thousands; NZDIGIT: 1 to 9 */
                | NZDIGIT DIGIT? ( GROUP DIGIT DIGIT )* GROUP DIGIT DIGIT DIGIT        /* indian (TW10) */
exponent      ::= ( "e" | "E" ) ( "+" | "-" )? DIGIT+                                  /* scientific (TR1) */
                | WS* ( "×" | "*" ) WS* "10" ( "^" "-"? DIGIT+ | SUPER-MINUS? SUPER-DIGIT+ )  /* timesTen (TR2); WS: extraSpace */
fraction      ::= ( DIGIT+ WS? )? ( DIGIT+ "/" DIGIT+ | VULGAR )                       /* fractions (TR17) */
unit          ::= product ( "/" ( factor | "(" product ")" ) )?                        /* TW12 */
                | "1" "/" ( factor | "(" product ")" )                                 /* 5 1/m (TR23) */
product       ::= factor ( ( "·" | "*" | " " ) factor )*                              /* " ": spaceProduct (TR18) */
factor        ::= SYMBOL power?
power         ::= "^" "-"? DIGIT+ | SUPER-MINUS? SUPER-DIGIT+
```

`SUPER-DIGIT` is U+2070, U+00B9, U+00B2, U+00B3, U+2074 to U+2079; `SUPER-MINUS` U+207B; `VULGAR` a character of
general category No with a numeric value of the form `n/d` in the Unicode Character Database (U+00BC to U+00BE,
U+2150 to U+215E, U+2189); `SYMBOL` a symbol of the codec's vocabulary (TV1); `WS` white space: the characters of
general category Zs and the tab U+0009, a Cc character the readings in use accept (D66).

### 5.2 Meaning and refusals

**TR1 to TR24** give each flag's meaning. A codec reads what it writes (TW21): `negative: "parentheses"` reads
parentheses, `position: "before"` a unit before, `fractions: true` fractions, whatever its reading. A codec reads its
vocabulary's units; points are read by their own writing (`pointText`). The named readings take their flags from
[spec/options.json](../spec/options.json) and their bounds from TR20; units-golden's codecs state bounds of 1000.

**TR25. Refusals.** A refused text names its reason (D66, op `read`). Every parse of the grammar with every
production is kept, each with the flags it uses. First, a text longer than `maximumLength` is `range`, and one
holding a digit of another script `digits`. Where the codec allows no parse: a symbol position holding no symbol of
the vocabulary, `unknownSymbol` (a token of symbol characters, TV1: `5 x`; `5 e3` is `syntax`); a unit alone,
`noAmount`; a text no production admits, `syntax`; else the first flag, in the order TR1 to TR18, that the parses
missing the fewest flags need (`compound` for `1 h 30 min` where the reading lacks it). Where it allows some: their
values, the same, read; different, `ambiguous` (TR23); none, the first of `range` (an exponent past
`maximumExponent`, a unit's power past 1000), `zeroDenominator`, `improperFraction` (a whole part before a fraction
`n/d` not `0 < n < d`), `compoundOrder` (TR16's order and dimension), `excessDecimals` (TR19 `reject`).

| Id | Flag or rule | Reads | Status |
| --- | --- | --- | --- |
| TR1 | `scientific` | `5e10`, `5E-2`, `1.5e+2` | source: CLDR 49 `exponential` `E` |
| TR2 | `timesTen` | `1.5×10^3`, `1.5×10³`, `5*10^3`, `1.5 × 10^3` with extraSpace (SI Brochure 5.4.6 writes `25 × 60.5`); never the half-high dot (`1.5·10^3` refused, where units-golden reads it) | source: SI Brochure 5.4.6, "When multiplying numbers only the multiplication sign × should be used. For example, 25 × 60.5 but not 25 ⋅ 60.5"; `*` is a decision |
| TR3 | `plus` | `+5 m` | source: CLDR 49 `plusSign` |
| TR4 | `unicodeMinus` | `−5 m` (U+2212) | decision: the Unicode MINUS SIGN; CLDR writes U+002D |
| TR5 | `bareFraction` | `.5 m` | decision: read although TW6 writes `0.5` |
| TR6 | `trailingPoint` | `5. m` (no named reading sets it) | decision |
| TR7 | `leadingZeros` | `007 m`, and a leading zero in an exponent (`m^02`) | decision |
| TR8 | `extraSpace` | spaces around the text, and repeated between amount and unit | decision |
| TR9 | `attachedUnit` | `5m` where the codec writes `5 m` | decision: read although TW1 writes the space |
| TR10 | `lookalikes` | any Zs space for a space group mark, `’` for `'` and back, `–` as a minus | source for the spaces: UCD 18.0, U+2009, U+202F, U+00A0 decompose to U+0020; decision for the rest |
| TR11 | `ungrouped` | integer digits without group marks where the codec groups them | decision; grouped decimal digits are not read (TW8) |
| TR12 | `unitless` | an amount alone, dimensionless | source: SI Brochure 5.4.7, "values of quantities with the unit one can be expressed simply as numbers" |
| TR13 | `unitBefore` | `m 5` where the codec writes the unit after | decision |
| TR14 | `parentheses` | `(5 m)`, `(5) m`: negative | source for `(5 m)`: CLDR 49 accounting patterns; decision for `(5) m` |
| TR15 | `anyCase` | units in any letter case | **deviation**: NIST SP 811 6.1.2, case is significant; an invalid codec for a vocabulary whose symbols differ only by case |
| TR16 | `compound` | `1 h 30 min`, `5 ft 10 in`, `1 km 200 m`: one dimension, units decreasing, each later part less than one of the unit before, a sign only in front; decimals are read in any part (`1.5 h 30 min` is 2 h), open in step 3 | source: SI Brochure 5.4.3 excepts time and plane angle from TW4: `22° 12′` is read where the vocabulary declares `°` and `′`, though their dimension is one; reading other dimensions is a decision |
| TR17 | `fractions` | `1/3 h`, `4/3 h`, `1 1/2 h`, `½ h`, `1½ h`: a whole part only before a fraction `0 < n/d < 1` (`1 0/3 h` refused); a zero denominator refused | values: UCD 18.0 numeric values (`½` is `1/2`); the forms are a decision |
| TR18 | `spaceProduct` | `9.81 m s^-2` | source: NIST SP 811 6.1.5, "a halfhigh (that is, centered) dot or a space" |
| TR19 | `excessDecimals` | `keep`, `reject` or `round` decimals beyond the precision, or digits beyond its significant ones (D77) | decision |
| TR20 | `maximumExponent`, `maximumLength` | the largest exponent read (`e`, `×10`, and a unit's power of ten past its vocabulary's), the longest text; by default 10000 and 16384, so that every value of the range is read ([decisions.md](decisions.md) D49) | decision; a unit's exponents are at most 1000 whatever the reading, in the unit read once its factors are combined (`m^1000·m^1000` refused) |
| TR21 | always | `µ` (U+00B5) and `μ` (U+03BC) alike | source: UCD 18.0, U+00B5 decomposes to U+03BC |
| TR22 | always | digits other than U+0030 to U+0039 refused (`٥ m`) | decision: the `latn` numbering system of CLDR only |
| TR23 | always | no ambiguity resolved by guessing: `1,234 km` is 1 234 km where `,` groups, 1.234 km where it is the decimal mark, refused where no digits are grouped; `5 1/m` refused where spaces group digits; `m 5 km` (a unit on both sides) refused | decision |
| TR24 | always | a unit alone, with no amount, refused (`m`) | source: NIST SP 811 7.8 |

## 6. Vocabularies

**TV1. Symbols.** A symbol names one unit, never two; symbols and base names hold no space (Zs), no invisible
character (general categories Cc and Cf, such as U+200B ZERO WIDTH SPACE or U+202E RIGHT-TO-LEFT OVERRIDE), and
none of `·`, `*`, `/`, `^`, parentheses or superscripts; a symbol holds no character a number's writing uses (digits
and other numbers, signs, decimal and group marks, `×`, parentheses), so it never reads as part of an amount (`e3`,
`½m`). Source for the invisible characters: UCD 18.0 general categories; the rest decided in D62. The micro sign and
the Greek mu read alike (U+00B5 decomposes to U+03BC, UCD); the declared spelling is written.

**TV2. Factors.** A factor is a positive exact number within 65,536 bits; a power of ten `10^n` with `|n| ≤ 16384`,
checked before it is computed. Every implementation accepts powers of ten within D47's range, `|n| ≤ 9999` (D62).

**TV3. Merging.** Two vocabularies merge when no symbol names two units across them and every unit they share is
written with one symbol; the merge is the same in either order, or refused (D63, op `merge`).

**TV4. Aliases.** When several symbols name one unit (`Hz` and `Bq`), the first declared is written where a codec
chooses the unit without naming it (the base unit, and `compact`'s powers of ten, D78); a dimension's name writes its
base unit only where no symbol is declared for it (D62).

**TV6. Symbols, not names.** A vocabulary holds unit symbols; symbols and names are not mixed. Source: NIST SP 811
6.1.7, "Unit symbols and unit names are not used together".

<!-- reviewed at spec 0.11.0, content 4754efb1c66002cd -->
