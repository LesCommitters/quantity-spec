# Choosing: precision, then representation

Two different kinds of decision, never to be mixed:

- **Precision** is set by the *specification*, through levels. It changes outcomes: the oracle gives the exact one, and an
  implementation holding less declares the level for it in its profile (`decimal-amounts`, `rational-only`); a
  case's `levels` gives the outcome accepted under that level, so the suite is the same and the profile names the
  level.
- **Representation** (the ADT) is decided by the *implementation*. It never changes an outcome, only cost and what
  can be observed. It must pass its own groups (its fibres: the writings of one value), and the suite is the same
  whichever is chosen.

A library is a profile (its operations, the levels it declares, its representations) plus a representation per sort
that is valid for that profile.

## 1. Precision (a level in the profile: changes outcomes)

| Precision | Numbers held exactly | `1 m ÷ 3 s` | `√2 m`, `30°` in rad | Approximation | Typical domain |
| --- | --- | --- | --- | --- | --- |
| **Decimal** | ℤ[1/10], finite decimals | `non-terminating` (a rational, or rounded when asked) | `irrational` (√2, π/180 in rad); `unsupported` (π, with the level `rational-only`) | explicit only: a scale and a mode | money, invoices, accounting |
| **Rational** | ℚ | `1/3 m/s`, exact (the rest in the unit's factor) | `irrational` (√2); `unsupported` (π, the level `rational-only`) | explicit only | exact conversions, units engineering |
| **Symbolic** | a field where equality is decidable: ℚ(π) (specified), algebraic numbers (to come) | `1/3 m/s` | `π/6 rad` exact; `√2 m` exact once algebraic numbers are specified, `irrational` until then | on demand, to a stated precision and mode | science, geometry, angles |
| **Fixed precision** (not yet specified) | p significant digits (or a fixed scale), every result rounded by a stated mode | `0.3333… m/s` (p digits) | `1.414… m` (p digits) | always, as the context says, deterministically | measurement, engineering, IoT |
| **Binary float** | IEEE 754 doubles | inexact | inexact | implicit, binary | interop only: to be read as the shortest decimal at the boundary (not yet specified), never a conformant precision |

Each row is a precision: the exact outcomes are the theory's, and a row holding less declares its level
(`decimal-amounts`, `rational-only`), or is not yet specified. What a row cannot hold is refused with a named reason, never silently
approximated. Fixed precision is the decimal row with a context (precision, mode, exponent range), and the context is
part of the profile, so it is persisted with the data, unlike decNumber's.

## 2. Representation (in the implementation: changes cost, never outcomes)

| ADT | Its own group (fibres to test) | Equality | Sum | Product | Keeps the user's unit | Valid for |
| --- | --- | --- | --- | --- | --- | --- |
| **Reduced fraction** (numerator, denominator; gcd 1), Lean's `Rat` | trivial: one value, one writing | structural | gcd each time | gcd each time | no (a unit beside it) | rational, symbolic coefficients |
| **Coefficient × 10^e** (BigDecimal) | trailing zeros: ℤ | after normalising | align exponents | cheap | no | decimal, fixed precision |
| **Amount × unit factor** (amount a decimal, factor in ℚ>0) | ℚ>0 acting on (amount, factor), and trailing zeros | cross-multiplied | align, then factors | cheap, factors multiply | yes: the unit, not the digits (12.50 € and 12.5 € are one value: notation-not-precision) | rational, decimal |
| **Integer count of a quantum** (cents as a big integer) | none, for one fixed quantum | structural | integer | rescale | one quantum only | decimal at a fixed scale |
| **Field element** (polynomial in π over ℚ; algebraic number: minimal polynomial and isolating interval) | its normal form | normal forms, decidable by construction | polynomial | polynomial, then reduced | no | symbolic |
| **Interval or ball** | none (a set, not a value) | refused when undecidable | interval | interval | no | approximation on demand, to a stated precision |

The rule that selects a representation for a profile:

1. its map to values is a morphism for every operation the profile selects;
2. it passes its own group's generators (the trivial group passes by construction, so reduced fractions cannot get
   C1 wrong; amount × unit factor has the largest group and needs the most tests);
3. it can hold every value the precision can produce (a fixed quantum cannot hold `1/3`; a reduced fraction cannot
   hold `π`);
4. it supports the observers the profile selects (writing as written needs the user's unit kept).

Among the representations left, the choice is cost.

## 3. Dimension (a level in the profile, with its own representations)

| Choice | Holds | Static (in the types) | Dynamic (a vector or map) |
| --- | --- | --- | --- |
| **ℤ^B** | integer exponents | literal integers in types (TypeScript, Lean) | exponent vector |
| **ℚ^B** | fractional exponents, `V/√Hz` | rational literals in types; harder in TypeScript | rational exponent vector |
| **Kinds** | kinds sharing a dimension (torque vs energy, Hz vs Bq) | tagged types | a kind tag beside the vector |

Static and dynamic dimensions must refuse the same operations: the types are one more representation, and their
refusals are checked against the suite's `refused` cases.

<!-- reviewed at spec 0.10.0, content 43ff7f2ea4d26674 -->
