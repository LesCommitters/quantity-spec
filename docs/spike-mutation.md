# Spike: flat cases against seeds and generators

Run on 2026-12-04 against the TypeScript library, locally, with the units-golden operation data.

- **Flat arm:** the 6,748 flat cases (every orbit written out).
- **Layered arm:** the 407 seeds only, and 8 orbit variants per seed generated at run time from the groups: each
  argument acted on by a random product of the generators 10, 2, 5, 3 and 7 (exponents −2 to 2) or given trailing
  zeros, a sum's terms shuffled; each variant checked against its seed's outcome, with no oracle. Three seeds of the
  random generator.

Before mutating, the layered arm found a live bug the flat arm passed: `1e999997 km + 1.000 m` threw while
`1e1000000 m + 1 m` gave a value (a size bound measured on the writing; C1 and C4). It was fixed by measuring the
bound on the values.

| Mutant (reintroduced) | Class | Flat | Layered (3 seeds) |
| --- | --- | --- | --- |
| M1 divide refuses what its written unit cannot hold (historic) | C1 C3 | killed | killed ×3 |
| M2 pow's limit on the writing (historic) | C1 C4 | killed | killed ×3 |
| M3 divideRounded in the operands' units (historic) | C1 C2 | killed | killed ×3 |
| M4 a negative power refuses a non-decimal inverse (historic) | C1 C3 | killed | killed ×3 |
| M5 sum's gap measured on the writing (the live bug) | C1 C4 | **survived** | killed ×3 |
| M6 zero shifted like any amount (historic) | C4 | survived | survived |
| M7 half-even ties to odd | C2 | killed | killed ×3 |
| M8 allocation ties to the last | C2 | killed | killed ×3 |
| M9 conversion forgets the source unit's factor numerator | C1 C2 | survived | survived |

**Score:** flat 6/9 with 6,748 cases; layered 7/9 with 407 seeds (6% of the data) and the group generators.

**What it says:**
- Generators beat enumeration: random products of generators reached a writing (an extreme exponent with trailing
  zeros) that the enumerated strategies never wrote out.
- Both arms miss M6 and M9: these are seed gaps, not generator gaps. No seed has a zero at an extreme exponent, and no
  seed converts *from* a unit whose factor has a numerator other than one. Each becomes a seed (the ratchet), and the
  extremes strategy must include zero.
- The criterion fixed before the run (layered kills at least as many with under a tenth of the data) is met.

Not yet done: the same run against the Lean library; mutants generated per operator rather than only historic ones.
