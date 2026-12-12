# User stories

Personas: an **app developer** (invoices, a lab tool, an IoT pipeline); a **data engineer** (stores and exchanges
quantities); a **library implementer** (a new language); an **auditor** (scientist, accountant, certifier); an **AI
assistant** acting for any of them. Stories name others as lenses on these: a **physicist**, an **electrical
engineer**, an **accountant**, an **analyst**.

## Discover
1. As an app developer, I want to see in a minute what "correct" means here (values exact, equal values same
   outcome, nothing rounded unless asked, refusals named), with worked examples (1 km ÷ 3 min, 100 € ÷ 3,
   20 °C + 5 K). *Acceptance:* every example is a seed case that runs.
2. As an app developer, I want to know whether my domain is covered (currencies, temperatures, angles, dB), and what
   is refused when it is not. *Served by:* the capabilities, each out-of-scope item with a stated refusal.
3. As an AI assistant asked "which units library for invoices?", I want a short authoritative entry point.
   *Served by:* `llms.txt`, `AGENTS.md`.

## Choose and configure
4. As an app developer, I want to answer domain questions, not mathematical ones, and get a profile ("invoices in
   EUR and USD, cents, totals reconcile" → quotients exact, rates dated, allocation by largest remainder, kinds off).
   *Acceptance:* the profile validates, and each choice quotes its trade-off.
5. As an app developer, I want to see what changes between two alternatives on my own examples (1 km ÷ 4 h under
   `exact` and under `decimal-in-base`).
6. As an app developer, I want the implementations conformant to my profile, at which level and cost.

## Integrate and use
7. As a physicist, I want sin(30°) or √2 m exact as symbols, and a decimal only on demand, to a stated precision and
   rounding mode. *Served in part:* π exactly (`symbolic-factors`), roots rational or named `irrational`
   (`rational-exponents`); √2 and sin(30°) as exact values need algebraic numbers and trigonometry
   (docs/next-specs.md).
8. As an app developer, I want an impossible operation to be a type error (1 m + 1 s) and an undefined one a named
   outcome (÷ 0), with one reason when several apply.
9. As an accountant, I want 100 € in three shares to sum back to 100 €, deterministically, whatever units it was
   written in.

## Persist, exchange, upgrade
10. As a data engineer, I want a quantity written by one implementation read identically by another (Lean writes,
    TypeScript reads, the same value).
11. As a data engineer, I want a reader without symbolic support to refuse a stored π/180 rad, not misread it.
12. As a data engineer, I want to know what changes when the vocabulary or the specification version moves (a diff of
    outcomes between versions).
13. As an accountant, I want a conversion at a past date's rate to stay reproducible.

## Trust and audit
14. As an auditor, I want to check a disputed result against the oracle, independently of every library.
15. As an auditor, I want evidence of how thoroughly a library is tested: mutation score, generator coverage, the
    ratchet of past counterexamples.
16. As anyone who finds a bug, I want to report it as one minimal case (a seed and a group element) that then
    protects every library.

## Implement and contribute
17. As a library implementer, I want to start from the specification, not from another library's code:
    representation catalogue, seeds, an interpreter template.
18. As a library implementer, I want to grow one level and one capability at a time, and claim exactly what passes.
19. As a library implementer, I want my private representation choices (`number` or `bigint` digits, caches) tested
    by the same interpreter, through generators I declare.
20. As a contributor, I want to add a choice or a capability without changing the meaning of existing profiles.

## Domains added with the capabilities
21. As an electrical engineer, I want impedances as complex quantities, combined in series and in parallel, and an
    order on them refused rather than invented. *Served by:* `complex-quantities` (Steinmetz's rules as tests).
22. As an analyst, I want a mean, a variance and a standard deviation with their units (the variance in the unit
    squared), the sample and the population variance told apart by name, and a root that is not rational named.
    *Served by:* `statistics`.
23. As an app developer, I want a test such as `a < b and c < d` to say why it cannot answer (1 m < 1 s is refused,
    not false), under a logic I declare. *Served by:* `logic` (strict, Kleene, sequential).
24. As an accountant, I want a ledger where an unbalanced posting is refused and changes nothing, and where every
    rounding and allocation is posted, so the trial balance always holds. *Served by:* `state-machines`, in the
    `ledger` and `invoices-ts` profiles, with `roundMinor` for the currency's minor unit.
25. As an app developer with large amounts, I want each operation's cost bounded by the length of its writing, and
    a library's growth measured against that bound. *Served by:* `cost`, for sum, subtract, compare, normalise,
    multiply, divide and round so far; the other operations are not measured yet.
26. As a library implementer, I want each capability's tests, sources and levels on one page, current with the spec.
    *Served by:* docs/capabilities.md, built by `lake exe docs` and checked by tools/check.sh.

<!-- reviewed at spec 0.11.1, content 6be266a91b666137 -->
