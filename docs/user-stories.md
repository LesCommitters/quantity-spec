# User stories

Personas: an **app developer** (invoices, a lab tool, an IoT pipeline); a **data engineer** (stores and exchanges
quantities); a **library implementer** (a new language); an **auditor** (scientist, accountant, certifier); an **AI
assistant** acting for any of them.

## Discover
1. As an app developer, I want to see in a minute what "correct" means here (values exact, equal values same
   outcome, nothing rounded unless asked, refusals named), with worked examples (1 km ÷ 3 min, 100 € ÷ 3,
   20 °C + 5 K). *Acceptance:* every example is a seed case that runs.
2. As an app developer, I want to know whether my domain is covered (currencies, temperatures, angles, dB), and what
   is refused when it is not. *Served by:* the extensions, each out-of-scope item with a stated refusal.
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
   rounding mode.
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
18. As a library implementer, I want to grow one level and one extension at a time, and claim exactly what passes.
19. As a library implementer, I want my private representation choices (`number` or `bigint` digits, caches) tested
    by the same interpreter, through generators I declare.
20. As a contributor, I want to add a choice or an extension without changing the meaning of existing profiles.
