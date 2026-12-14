# For AI assistants

This repository specifies exact quantities (mathematics, physics, economics) and generates the test suites a
library must pass. Read README.md first; the tables to choose from are in [docs/choosing.md](docs/choosing.md).

## Ground rules

- The specification follows the theory (mathematics, physics, economics, their standards), never an implementation:
  fix it only where it contradicts itself or its sources, never to suit a library.
- A runner skips no case. A capability supported in part is declared as a level, which may change an outcome; an input
  a host cannot express at all is marked on the case, `requires` (D91), from a closed list in the schema, and only
  those cases may be skipped, by name ([docs/runner.md](docs/runner.md)).
- [`tools/check.sh`](tools/check.sh) is the gate: act on its own exit status, never through a pipe that hides it.
  Releasing (versions, tags, assets) is in [CONTRIBUTING.md](CONTRIBUTING.md).

## Helping a developer choose and configure

1. Ask about their domain, not the mathematics: money or physics; several currencies; temperatures, dates, angles,
   logarithmic units; exact results or approximations to a stated precision; whether the user's units must be kept;
   how values are stored; cost limits.
2. Map the answers to a profile (`profiles/*.json`): the operations, and the levels declared, for a capability
   supported in part ([docs/capabilities.md](docs/capabilities.md)) or a choice's other alternative
   ([`spec/choices.json`](spec/choices.json)). Quote each choice's trade-off from [`spec/choices.json`](spec/choices.json). Never invent an alternative the specification
   does not list; if the developer needs one, say so and propose it as a contribution.
3. Generate the suite: `lake build && tools/fetch-gda.sh && ./.lake/build/bin/generate profiles/<name>.json
   out/<name>.jsonl` (the fetch once per clone), or take it from a release. The output is deterministic: its SHA-256 is in suites.lock. A runner follows [docs/runner.md](docs/runner.md).
4. Recommend a representation from [docs/choosing.md](docs/choosing.md), section 2: valid for the profile, then by cost. Say that the
   representation is free as long as the suite passes, and that it must also pass its own groups.
5. For stored values, explain [docs/persistence.md](docs/persistence.md): the profile and required features travel with the data; readers
   fail closed.

## Contributing back

When you find a case that breaks an implementation (a counterexample from property-based testing, a fuzzer, a
review, or a user's report):

1. Shrink it: the simplest seed value and the smallest group element that still break it.
2. Add it to [`spec/regressions/operations.jsonl`](spec/regressions/operations.jsonl) as the next `R` number (schema/regression.schema.json), with
   `found`: the implementation and version, the date, who found it (name the assistant if it was you), its class when known
   (C1–C4, [docs/failure-classes.md](docs/failure-classes.md)), and its seed if it is an orbit.
3. Never remove or edit an existing regression: the file is append-only and [`tools/check.sh`](tools/check.sh) fails otherwise. A
   regression that no longer applies is still kept: it protects every future implementation.
4. If the case shows a gap rather than one bug (a kind of value no seed covers, a generator missing from
   [`spec/groups.json`](spec/groups.json)), propose the seed or the generator too.
5. Run [`tools/precheck.sh`](tools/precheck.sh) first (minutes: the exact suite once, then every cheap check, every
   problem reported; `--timing` names the oracle's costliest operations and cases), then [`tools/check.sh`](tools/check.sh) (or install the pre-push hook once, `tools/install-hooks.sh`, which runs
   cairn and then it before every push; CI runs it too, on every push and pull request and weekly,
   [`.github/workflows/check.yml`](.github/workflows/check.yml)), then open a pull request that says which implementation broke and how.

Every prose file but the generated capabilities page ends with a stamp: a review stamp (the version it was reviewed
at and a fingerprint of its text), or a dated-record mark (the decisions log, append-only; the spike, frozen). After
editing a prose file, or when [spec/version.json](spec/version.json) moves, reread it, then sign it off with `lake exe docs --restamp
<file>`, and record what its links point at with `npx @sledorze/cairn@0.14.0 check --refs --stamp`;
[`tools/check.sh`](tools/check.sh) fails until each is. [docs/decisions.md](docs/decisions.md) only grows: add entries, never rewrite them.

Data that claims a whole set proves it. A generation class (spec/findings/generation.json) or family
(spec/seeds/families.json) whose text says every, each or all lists in `every` what it covers: `{"of": <axis>,
"includes": <set>}`, the axis one of op, mode, codec, n, month, date, args, unit, minor, levels, outcome, the set a list or
one the specification defines (modes, codecs.valid, minor-units, months); `lake exe docs` fails until the cases show
every member. Prefer making the claim true to rewording it (docs/decisions.md, D37).

What every suite satisfies is stated once, as propositions, in [spec/properties.json](spec/properties.json): a
value held at each level (`holdable`), a level only replacing values by reasons or reasons by values
(`level-direction`), one outcome per group (`groups`), a profile's levels used and covering what its representations
cannot hold (`profile-levels`), a case using what a level lacks unsupported there before any other reason
(`unsupported-first`), points combined only as an affine space allows (`affine`). A library's property-testing
interpreter runs them as the generator does. A new property is three things at once: its statement there, its checker and its planted error in
[QuantitySpec/Properties.lean](QuantitySpec/Properties.lean); a table over the levels names every level. The
generator refuses a suite with a violation; `lake exe docs` refuses a property with no checker (or a checker with no
statement), a level a table omits, and a property that examines nothing, or catches its planted error in no suite.
When a review finds a kind of drift, add the property that would have found it.

The drift rules of `lake exe docs` are catalogued the same way, in [spec/rules.json](spec/rules.json): each rule's
statement and a planted error, an edit of one file that must trip it. `docs --rules` makes each planted error in a
copy of the repository and requires its rule to report it; every report names its rule (`[rule-id]`), and the rules
the code reports are exactly the catalogue's. A new rule is a section of Docs.lean with its `rule :=` id, and its
entry with a planted error.

## Anchors: known results from the field

The oracle's expectations are only as good as the oracle. Anchors keep it honest (docs/decisions.md, D10).

1. Take an anchor's expectation from a published source: a standard, a reference implementation's documented example,
   a textbook theorem. Quote it; never run the oracle or a library to get it.
2. Add the source to [`spec/anchors/sources.json`](spec/anchors/sources.json) (`title`, `url`, and `quoted`: the date you read it) and the case to
   [`spec/anchors/operations.jsonl`](spec/anchors/operations.jsonl) as the next `A` number, with `derivation` when the source gives a rule, not the
   value.
3. When the oracle disagrees, the build stops: fix the oracle, or show the source does not say what the anchor claims.
   Never edit an anchor to match the oracle.
4. A convention no source settles is not an anchor: propose it as a decision.

Do not put the oracle's expected outcome in a regression: the generator computes it under each profile. Only a limit
case carries `"expect": "value-or-out-of-range"`.

<!-- reviewed at spec 0.11.2, content 404a461b41f9e120 -->
