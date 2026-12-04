# Where the theory is taken from

A source is cited only for what it says verbatim, and enters with its worked examples as tests (D18). The order
below is the order of authority: a primary source wins over a guide derived from it, a guide over an encyclopedia.

| Topic | Primary (free) | Primary (paywalled, cited through a free derivative) | Secondary used |
| --- | --- | --- | --- |
| Quantities, kinds, dimension one | JCGM 200:2012 (VIM) | ISO 80000-1 | NIST SP 811 ch. 4 and 7 |
| Units, prefixes, notation | BIPM SI Brochure, 9th ed. (2019) | ISO 80000-1 (7: notation), ISO 80000-2 (signs) | NIST SP 811 ch. 6 (2008, before the 2019 redefinition), SP 330 |
| Defining constants | SI Brochure 2.2; CODATA (NIST) | | NIST, Meet the constants |
| Conversion factors | NIST SP 811 Appendix B (bold exact) | | |
| Machine syntax for units | UCUM | | |
| Decimal arithmetic, rounding | Cowlishaw, General Decimal Arithmetic (spec and decTest) | IEEE 754-2019 | Java RoundingMode, Wikipedia |
| Complexity | Knuth, TAOCP vol. 2; Brent and Zimmermann, Modern Computer Arithmetic | | Wikipedia, Computational complexity of mathematical operations |
| Currencies | ISO 4217 list one (SIX) | | |
| Calendars | | ISO 8601-1:2019 | Wikipedia; java.time |
| Logarithmic quantities | SI Brochure (Table 8), NIST SP 811 ch. 5 | ISO 80000-3 | Wikipedia, Decibel (Peters) |
| Apportionment | Balinski and Young, Fair Representation (book) | | Wikipedia |
| Empty product, complex numbers, statistics | | | Wikipedia (Empty product; Complex number; Electrical impedance; Standard deviation; Variance) |
| Logic | Kleene, Introduction to Metamathematics (1952, a book) | | Wikipedia (Three-valued logic; Short-circuit evaluation) |
| Bookkeeping, model-based testing | | | Wikipedia; Claessen and Hughes (QuickCheck, 2000) |

The audit that wrote this table refuted the earlier search in part: NIST SP 811 and Wikipedia stood in for the VIM
and the SI Brochure, both free. Reading them changed the spec: the VIM makes heat capacity and entropy different
kinds although the unit J/K cannot tell them (a value may declare its kind); the SI Brochure makes angle a different
kind from other length ratios (rad against m/m). Next to re-anchor on primaries: notation (SI Brochure 5), the
decibel (SI Brochure Table 8), and UCUM's syntax, whose bracketed constants ([h], [c]) the spec already uses.
