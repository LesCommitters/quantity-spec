# Running a suite

A **suite** is a JSON Lines file: one case per line, each valid against
[schema/case.schema.json](../schema/case.schema.json). Get it from a release (`<profile>.jsonl.gz`, built by
[`tools/release.sh`](../tools/release.sh)) or generate it (below), and check its SHA-256 against [suites.lock](../suites.lock): the same
specification version and profile give the same bytes.

A runner, in any language:

1. **Runs the suite of its profile**, cut by the profile's operations, every case: a capability supported in part is
   declared as a level (step 3), never by skipping cases ([capabilities.md](capabilities.md)), but one: a case whose
   `requires` names a capability of the host its input needs (`unbounded-duration`, D91), which a host lacking it
   skips and reports under that name. `features`
   say where a case comes from (`class:`, `boundary:`, `anchors`, and `capability:` on the captured tests, from the literature and from review), for
   reports.
2. **Evaluates** `op` on `args` (writings such as `1.5 km`, or the argument forms of the schema) with the case's
   parameters (`unit`, `scale`, `mode`, `n`, `ratios`, `parts`, `logic`, …), or runs `steps` on `model` for a
   `sequence`.
3. **Compares** with `expect`, exactly. A library that declares a level `L` (a profile's `levels` names them) may
   answer `levels[L]` instead; nothing else. The suite is the same whatever the levels: two profiles differing only in
   levels have one suite. `"malformed"` means the request must be rejected before any operation; `"value-or-out-of-range"` (a limit
   case) accepts `out-of-range`, or a value that is its `limit`: by equality where `limit` writes it (`far`: sign,
   numerator, denominator, power of ten, every integer a decimal text), by every probe where it is too large to write
   (`probes`, spec/probes.json: sign, order, leading digits, valuations at 2 and 5 and the unit parts there, lengths,
   residues modulo the case's two primes), computed from the library's own form without expanding it; a `roundTrip` with `refusable` may refuse. Cases sharing a `group` have one
   expected outcome; at a level each member gives the group's outcome there or that level's reason, its path
   crossing a value the level cannot hold (`(1 km ÷ 3) × 3` at `decimal-in-base`).
4. **Times** the cases carrying `cost`: per `family`, fits the growth exponent in `n` and checks it against
   `max(bound, read)` (+0.5).
5. **Reports** a failing case by its `about`; a case that breaks a library becomes a regression (AGENTS.md).

Outcome forms (values, points, complex values, levels, dates, texts, reasons, comparisons, booleans, shares and
sequences) are defined in the schema and in [capabilities.md](capabilities.md#outcome-formats).
[CHANGELOG.md](../CHANGELOG.md) lists what changed between versions.

<!-- reviewed at spec 0.11.1, content d893a1ba08dbe5df -->
