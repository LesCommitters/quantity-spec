# quantity-spec

The conformance suite for libraries of exact quantities: money, measurements, temperatures. Over 109,000 cases, each
expected outcome computed from the mathematics, physics and economics of quantities, never from what some library
happens to do.

Quantity libraries fail in the same places, quietly. A sum drifts by a cent. Two temperatures add up. A torque is
printed in joules. A total split three ways loses a cent. A rounding tie goes the wrong way, or a value written out
does not read back as itself. The tests a library's authors write catch the bugs they thought of. This suite is
derived from the theory, so it also checks the ones nobody thought of.

```json
{"about":"1 Gy + 1 Sv","args":["1 Gy","1 Sv"],"expect":"refused","op":"sum"}
{"about":"1000 N·m written compact","args":["1000 N·m"],"expect":{"text":"1000 N·m"},"op":"write","policy":"compact"}
{"about":"1 m allocated by [1, 1, 1] in quanta of 1 mm","args":["1 m","1 mm"],"op":"allocate","ratios":[1,1,1],"expect":[{"dimension":"m","value":"167/500"},{"dimension":"m","value":"333/1000"},{"dimension":"m","value":"333/1000"}]}
```

## What a suite gives you

- **Expectations from the theory.** An oracle runs the specification itself, nothing else, and computes every
  expected outcome. Laws (80 of them) and symmetries, such as a change of unit or a permutation of a sum's terms,
  multiply each seed into the cases that must agree with it. A case whose expectation disagrees with its seed stops
  the build.
- **Grounded in the literature.** The specification draws on 47 cited sources, among them the SI Brochure, NIST SP 811,
  the VIM, ISO 4217, ISO 80000 and the General Decimal Arithmetic tests. Its 279 findings, from the literature and from
  review, are each held by a named case. Every decision is recorded with its reasons.
- **The hard parts covered.** The cases span 21 capabilities:
  - *mathematics*: rational arithmetic, normalisation, rounding in every mode, apportionment, products, rational
    exponents, statistics, values in π;
  - *physics*: units, dimensional analysis, kinds of quantity (a gray is not a sievert), affine points
    (temperatures), logarithmic units (dB, Np), calendars, the SI defining constants, presentation;
  - *economics*: currencies, rates and minor units;
  - *computer science*: cost bounds, three-valued logic, state machines such as a double-entry ledger.
- **Text, both ways.** The suites read and write in locale notations (`1 234,5 km`, `(12.50) €`), compound amounts
  (`3 h 20 min`), fractions and unit ladders, and check that every writing reads back as the same value.
- **Your library, as it is.** A profile selects the operations you offer, and declares as levels what you support only
  in part: amounts held as decimals, integer exponents, no π. The levels give the outcomes you may answer instead.
  They never skip a case, and the cases are the same whatever the levels.
- **Limits and cost checked.** Values too large for any memory are compared by probes (sign, order, leading digits,
  residues) instead of being expanded. Timed families check each operation's growth against its complexity bound.
- **Fixed bytes, any language.** A suite is JSON Lines with a JSON Schema. A given version and profile always give
  the same bytes, locked by SHA-256 and attached to each release, so any language can run it.

## Libraries held to it

| Library | Language | Profile | Agreement |
| --- | --- | --- | --- |
| [blood-quantity](https://github.com/LesCommitters/blood-quantity) | Blood | `quantity-lean` | every case of 0.11.2 (109,947) |
| [effect-quantity](https://github.com/LesCommitters/effect-quantity) | TypeScript (Effect) | `quantity-ts` | every case of 0.11.2 (109,947) |
| [lean-quantity](https://github.com/LesCommitters/lean-quantity) | Lean 4 | `quantity-lean` | every case of 0.11.2 (109,946; the one unbounded-duration case is skipped, [D91](docs/decisions.md#d91-a-case-names-the-host-capability-its-input-needs-a-runner-skips-only-such-cases-by-name)) |

Writing a quantity library? Choose or write a profile, run its suite, and open an issue or a pull request to be
listed.

## Quick start

Take your profile's suite from a [release](https://github.com/LesCommitters/quantity-spec/releases) and check it:

```sh
profile=exact  # or decimal-in-base, ledger, invoices-ts, science-exact, quantity-ts
release=https://github.com/LesCommitters/quantity-spec/releases/download/v0.11.2
curl -LO $release/$profile.jsonl.gz -LO $release/SHA256SUMS
gunzip $profile.jsonl.gz && shasum -a 256 -c SHA256SUMS --ignore-missing
```

Then, for each line, evaluate `op` on `args` with the case's parameters, and compare your answer with `expect`,
exactly: a value, a text, or a reason (`refused`, `division-by-zero`, `non-terminating`, …). Report a failing case
by its `about`. [docs/runner.md](docs/runner.md) has the whole protocol: levels, groups, limits, timing. The case
format is in [schema/case.schema.json](schema/case.schema.json).

The profiles in [profiles/](profiles/) are starting points:

- `exact`: every operation, exactly;
- `decimal-in-base`: amounts held as decimals;
- `ledger`: accounting;
- `invoices-ts`: invoicing;
- `science-exact`: rationals and π.

[docs/choosing.md](docs/choosing.md) helps you pick a precision and a representation.

## Documents

- [docs/capabilities.md](docs/capabilities.md): every capability, by domain, with its theory, literature, levels and
  tests. Generated, and checked current.
- [docs/runner.md](docs/runner.md): running a suite, in any language.
- [docs/choosing.md](docs/choosing.md): choosing a precision (which changes outcomes) and a representation (which
  changes cost only).
- [docs/text.md](docs/text.md): reading and writing quantities as text.
- [docs/strategy.md](docs/strategy.md): how the specification is built, in one page. More on the build:
  - [docs/architecture.md](docs/architecture.md): the components derived from it, and each user story as a route
    through them;
  - [docs/failure-classes.md](docs/failure-classes.md): the four failure classes it targets;
  - [docs/generators.md](docs/generators.md): what makes a good generator.
- [docs/decisions.md](docs/decisions.md): every decision, with its reasons.
- [docs/sources.md](docs/sources.md): the theory's sources, ranked.
- [docs/next-specs.md](docs/next-specs.md): the capabilities to come.
- [docs/persistence.md](docs/persistence.md): stored values that carry their profile.
- [docs/prior-work.md](docs/prior-work.md): related work.
- [docs/user-stories.md](docs/user-stories.md): personas and stories.
- [AGENTS.md](AGENTS.md) and [llms.txt](llms.txt): a brief for AI assistants, from domain questions to a profile and
  its tests.
- [CHANGELOG.md](CHANGELOG.md): what changed in each version, and why.

Building the suites and contributing cases: [CONTRIBUTING.md](CONTRIBUTING.md).

## Licence

Apache License 2.0 ([LICENSE](LICENSE)) covers the specification, schemas, suites, tools and documents. The General
Decimal Arithmetic testcases are not part of this repository: [`tools/fetch-gda.sh`](tools/fetch-gda.sh) fetches them,
under their own terms.

<!-- reviewed at spec 0.11.2, content d2d44ebde1864c9a -->
