# For AI assistants

This repository specifies exact quantities (mathematics, physics, economics) and generates the test suites a
library must pass. Read README.md first; the tables to choose from are in docs/choosing.md.

## Helping a developer choose and configure

1. Ask about their domain, not the mathematics: money or physics; several currencies; temperatures, dates, angles,
   logarithmic units; exact results or approximations to a stated precision; whether the user's units must be kept;
   how values are stored; cost limits.
2. Map the answers to a profile (`profiles/*.json`): the choices of `spec/choices.json`, the operations, the
   extensions. Quote each choice's trade-off from `spec/choices.json`. Never invent an alternative the specification
   does not list; if the developer needs one, say so and propose it as a contribution.
3. Generate the suite: `lake build && ./.lake/build/bin/generate profiles/<name>.json out/<name>.jsonl`. The output
   is deterministic: the same profile gives the same bytes (`tools/check.sh` verifies it).
4. Recommend a representation from docs/choosing.md, section 2: valid for the profile, then by cost. Say that the
   representation is free as long as the suite passes, and that it must also pass its own groups.
5. For stored values, explain docs/persistence.md: the profile and required features travel with the data; readers
   fail closed.

## Contributing back

When you find a case that breaks an implementation (a counterexample from property-based testing, a fuzzer, a
review, or a user's report):

1. Shrink it: the simplest seed value and the smallest group element that still break it.
2. Add it to `spec/regressions/operations.jsonl` as the next `R` number (schema/regression.schema.json), with
   `found`: the implementation and version, the date, who found it (name the assistant if it was you), its class
   (C1–C4, docs/failure-classes.md), and its seed if it is an orbit.
3. Never remove or edit an existing regression: the file is append-only and `tools/check.sh` fails otherwise. A
   regression that no longer applies is still kept: it protects every future implementation.
4. If the case shows a gap rather than one bug (a kind of value no seed covers, a generator missing from
   `spec/groups.json`), propose the seed or the generator too.
5. Run `tools/check.sh`, then open a pull request that says which implementation broke and how.

Do not put the oracle's expected outcome in a regression: the generator computes it under each profile. Only a limit
case carries `"expect": "value-or-out-of-range"`.
