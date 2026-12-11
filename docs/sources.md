# Where the theory is taken from

A source is cited only for what it says verbatim, and enters with its worked examples as tests (D18). The order
below is the order of authority: a primary source wins over a guide derived from it, a guide over an encyclopedia.

The table names where each topic's theory comes from; the sources a test or an anchor cites, with the text quoted, are
those of spec/anchors/sources.json, a subset (docs/capabilities.md shows which per capability).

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
| Complex numbers | NIST DLMF §1.9; Steinmetz, Alternating Current Phenomena (1900, public domain) for impedance and admittance | ISO 80000-2 | Wikipedia (Complex number; Electrical impedance) |
| Statistics | NIST/SEMATECH e-Handbook 1.3.5.6 | ISO 3534-1 | Wikipedia (Standard deviation; Variance) |
| Empty product | NIST DLMF §5.4 (0! = Γ(1) = 1) | Knuth, Graham, Patashnik, Concrete Mathematics | Wikipedia (Empty product) |
| Logic | Stanford Encyclopedia of Philosophy, Many-Valued Logic (strong and weak Kleene); ECMA-262 13.13 (short circuit) | Kleene, Introduction to Metamathematics (1952) | Wikipedia (Three-valued logic; Short-circuit evaluation) |
| Bookkeeping, model-based testing | | | Wikipedia; Claessen and Hughes (QuickCheck, 2000) |

The audit that wrote this table refuted the earlier search in part: NIST SP 811 and Wikipedia stood in for the VIM
and the SI Brochure, both free. Reading them changed the spec: the VIM makes heat capacity and entropy different
kinds although the unit J/K cannot tell them (a value may declare its kind); the SI Brochure makes angle a different
kind from other length ratios (rad against m/m). Then re-anchored on primaries: notation on SI Brochure 5.2 (a space multiplies, as the half-high dot does; no
abbreviations, compound prefixes or lone prefixes), the non-SI units and the neper, bel and decibel on its Table 8
(which added l, dm, Gal and au, missing until then), and the bracketed constants on UCUM Table 6 ([c], [h], [k], [e]).
UCUM still defines μ0 exactly, as before 2019; the SI Brochure makes it measured, so it is no unit here. [hbar], [N_A],
[Δν_Cs] and [K_cd] are not UCUM symbols: the spec's own, in UCUM's bracket style.

Not usable: OpenStax textbooks forbid ingestion by language models in their terms, so none is quoted. The IEC
Electropedia and the Feynman Lectures refuse automated requests; impedance in series and parallel rests on
Steinmetz, who introduced the complex method, and its algebra on DLMF §1.9.

<!-- reviewed at spec 0.10.0, content 641df6f2ed72fa72 -->
