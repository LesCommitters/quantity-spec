# Prior work

Search summaries and recollection; to be confirmed against the sources before citing.

- **General Decimal Arithmetic** (Cowlishaw) and **IEEE 754-2008** decimal: cohorts (1.0 and 1.00 one value), an
  ideal exponent per operation, value-based comparison beside a total order on writings; the decTest suites (one
  case per line, refusal conditions, context directives). Adopt: outcomes on values, writings a documented choice.
  https://speleotrove.com/decimal/
- **Hoare (1972), Liskov and Zilles (1974)**: abstraction functions and invariants; the commuting square
  `abs(op(x)) = op(abs(x))`; for partial operations, defined on both sides alike (our C3).
- **Lean `Quotient.lift`, Coq setoids and `Proper`**: a function on a quotient needs a proof that it respects the
  relation, one per argument: our C1 as a proof obligation.
- **Reynolds (1983), Mitchell (1986)**: representation independence; outputs related on related inputs.
- **Metamorphic testing**: Chen et al. (1998); Segura et al., survey (TSE 2016); symmetry relation patterns (Zhou,
  Sun, Chen, Towey). None found that derives relations from group presentations and composes them.
- **Kennedy, dimension types** (1994, 2009): dimensions a free abelian group; a scaling theorem: programs
  well typed in units are invariant under changes of unit. Our G₁ tests are its exact, discrete form.
- **Resource attacks on decimals**: Elixir `decimal` CVE-2026-32686 (an unbounded exponent exhausting memory; fixed
  in 3.0.0 by bounds on the writing; confirmed at https://cna.erlef.org/cves/CVE-2026-32686.html); HotFuzz on Java
  BigDecimal; CVE-2019-2602 (OpenJDK, a slow BigDecimal to long conversion; confirmed at
  https://bugzilla.redhat.com/show_bug.cgi?id=1700440). No literature found on bounds stated on values rather than writings.
- **Knight and Leveson (1986)**: N-version programming; correlated failures (D5).
- **Richardson (1968)**: undecidability of equality for expressions with π, exp, sin (D3, D5).
- **Profiles and features**: W3C Content Negotiation by Profile; Delta Lake reader and writer features; ext4 feature
  classes; Avro schema resolution; FHIR `meta.profile`; BIPM D-SI.

<!-- reviewed at spec 0.11.1, content 7c9723c71a789326 -->
