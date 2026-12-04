# Decisions

All taken on 2026-12-04.

**D1. Groups come from the mathematics and the physics, not from the user.** Users select operations, choices and
observers. A representation's own fibres are tested, but they decide only cost. *Why:* a group is a symmetry of the
values (change of unit, of origin, permutations); making it optional would let a library be "conformant" while
giving different answers for 1 km and 1000 m.

**D2. Everything is à la carte through a profile.** Kinds, fractional exponents, symbolic factors, logarithmic units,
dated rates and calendars are all in scope; a profile selects; whatever is not selected is refused with a stated
reason. *Why:* there is no single best fit, only trade-offs; the specification states them, the user chooses.

**D3. Irrationals are symbols, approximated on demand.** Symbols are restricted to classes where equality is
decidable; an approximation is an explicit operation with a precision and a rounding mode. *Why:* an irrational
cannot be written as a decimal; implicit approximation is implicit rounding.

**D4. Persisted values carry their profile and required features, and readers fail closed.** *Why:* a value read
under another profile can change meaning (exact against decimal quotients); refusing is the only safe default.

**D5. One oracle, in Lean; no Python twin.** *Why not both:*
- *Independence is the only reason for two oracles, and a twin would not give it.* Versions written by the same
  people from the same understanding fail on the same inputs (Knight and Leveson, 1986): a twin repeats our
  misreadings of the specification instead of catching them.
- *The checks a twin would add exist already, stronger.* Proven laws rule out structural errors. What proofs cannot
  see, a definition wrong yet consistent with every law (a tie rule, a factor), is caught by seeds checked against
  cited authorities, and by the libraries themselves: the TypeScript library is an independent version, run against
  the same seeds at no extra cost.
- *Python's best argument, symbolic computation (sympy), fails on the mathematics.* Equality of expressions in π,
  exp and sin is undecidable in general (Richardson's theorem), so the specification restricts symbols to decidable
  classes (ℚ(π), algebraic numbers). There Lean computes exactly and proves the laws, while heuristic simplification
  is the less trustworthy oracle.
- *Lean already produces data.* The conformance runner is a compiled Lean program writing JSON lines; contributors
  read JSON, not the oracle. A second toolchain only adds maintenance and drift.
- `tools/operations.py` in units-golden stays only until the Lean oracle replaces it.

**D6. Tests are layered and must kill the historic bugs.** Seeds, generators, one interpreter per language, a
ratchet; adequacy is a mutation score. *Why:* flat cases grow as seeds × group elements^arguments × strategies ×
choices; orbit cases need no expected value, so they belong in generators.

**D7. An AI brief guides configuration.** `AGENTS.md` and `llms.txt`, checked against the specification. *Why:* the
first user of a profile is often an assistant; it must never invent a choice the specification does not list.
