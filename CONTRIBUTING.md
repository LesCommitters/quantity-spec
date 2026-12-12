# Contributing

A case that breaks a library becomes a regression: [AGENTS.md](AGENTS.md) says how to add one, and its seed or
generator when it shows a gap. Decisions are recorded in [docs/decisions.md](docs/decisions.md), which only grows.

## Building and checking

Lean (toolchain in `lean-toolchain`); curl and unzip to fetch the decimal testcases the generator checks; Node for
cairn in tools/check.sh:

```sh
lake build
tools/fetch-gda.sh  # once: the decimal arithmetic testcases, pinned by checksum, into .cache/ (never committed)
./.lake/build/bin/generate profiles/exact.json out/exact.jsonl
tools/precheck.sh # minutes: the exact suite once, then every cheap check (schema, findings, capabilities, drift,
                  # links), every problem reported; --timing names the oracle's costliest operations and cases
tools/check.sh   # every profile generated twice (in parallel; CHECK_JOBS limits it), byte-identical, valid against the schema
                 # and as locked; the captured tests met; the capabilities page current, no drift; regressions
                 # append-only; a clean pass is recorded (out/passed.tree), and pre-push does not repeat it
                 # (both cap the oracle's memory, tools/watchdog.sh: a generator past SPEC_MEMORY_KB, 3 GB by
                 # default, is killed and the run fails naming it, out/memory.log)
tools/release.sh # the release assets: gzipped suites and their SHA-256, matching suites.lock
tools/install-hooks.sh # once per clone: pre-push runs cairn, then tools/check.sh (Node required)
```

The oracle ([`QuantitySpec/Oracle.lean`](QuantitySpec/Oracle.lean)) evaluates any case on values; the generator ([`QuantitySpec/Generate.lean`](QuantitySpec/Generate.lean))
expands the seeds, families, laws, limits and regressions of `spec/`, adds orbits by the strategies of
[`spec/groups.json`](spec/groups.json) and seeded samples, takes every expectation from the oracle, and stops if an orbit disagrees with
its seed or a law's sides disagree.

## Releasing

A release is a tag `v<version>` matching [spec/version.json](spec/version.json), on a commit whose `tools/check.sh`
passed, with the assets of `tools/release.sh` attached: each profile's suite, gzipped, and `SHA256SUMS`, which match
[suites.lock](suites.lock). A minor version changes outcomes, a patch only adds cases or features
([CHANGELOG.md](CHANGELOG.md)).

<!-- reviewed at spec 0.11.0, content da1e63bd6eff68d3 -->
