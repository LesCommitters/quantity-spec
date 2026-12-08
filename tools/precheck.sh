#!/bin/sh
# The cheap checks first, all of them, before tools/check.sh: every suite generated once, in parallel (no determinism
# pass, no lock), then the schema, the captured tests, the capabilities page, the drift rules, units-golden's operation
# cases, the vendored files, the links; every problem reported, not only the first. Minutes, not the gate's
# hour: the gate runs once the precheck is clean. `--timing` names the oracle's costliest operations, properties and
# cases (SPEC_TIMING: slower, sequential), to find a slow path before a gate does.
cd "$(dirname "$0")/.."
problems=0
fail() { echo "precheck: $*"; problems=$((problems + 1)); }
lake build generate validate docs >/dev/null || { echo "precheck: the build fails"; exit 1; }
[ -f .cache/gda/anchors.jsonl ] || tools/fetch-gda.sh >/dev/null
mkdir -p out
# the oracle's memory cap (tools/watchdog.sh): a generator past it is killed, and named here
sh tools/watchdog.sh $$ out/memory.log &
# every suite: the capabilities page and the properties' drift sum over all of them
for p in profiles/*.json; do echo "$p out/$(basename "$p" .json).jsonl"; done |
  xargs -P "${CHECK_JOBS:-0}" -n 2 sh -c '
    ./.lake/build/bin/generate "$0" "$1" > "$1.log" 2>&1 || { echo "precheck: $0: generation failed ($1.log):"; tail -5 "$1.log"; exit 255; }' ||
  exit 1
if [ "$1" = "--timing" ]; then
  SPEC_TIMING=1 ./.lake/build/bin/generate profiles/exact.json out/exact.timing.jsonl 2> out/precheck.timing >/dev/null
  grep "^time " out/precheck.timing
fi
./.lake/build/bin/validate schema/case.schema.json $(for p in profiles/*.json; do echo "out/$(basename "$p" .json).jsonl"; done) >/dev/null ||
  fail "a suite breaks the schema"
./.lake/build/bin/generate profiles/exact.json --findings > out/precheck.findings 2>&1 || {
  grep -v "^cost " out/precheck.findings | tail -5; fail "a binding finding is not met"; }
# the drift rules run with the capabilities page; the other suites' properties are those of their last generation
./.lake/build/bin/docs out/exact.jsonl out/capabilities.md || fail "drift (above)"
cmp -s out/capabilities.md docs/capabilities.md || fail "docs/capabilities.md is stale: lake exe docs out/exact.jsonl docs/capabilities.md"
./.lake/build/bin/generate profiles/exact.json --agree spec/golden-operations.jsonl decimal-amounts > out/agree.log 2>&1 ||
  fail "units-golden's operation cases disagree with the oracle (out/agree.log)"
shasum -a 256 -c spec/vendored.sha256 >/dev/null 2>&1 || fail "a vendored file was edited (spec/vendored.json)"
npx -y @sledorze/cairn@0.14.0 check --refs >out/cairn.log 2>&1 || { tail -5 out/cairn.log; fail "links (out/cairn.log)"; }
[ -s out/memory.log ] && fail "the memory cap (out/memory.log): $(head -1 out/memory.log)"
if [ "$problems" -gt 0 ]; then echo "precheck: $problems problem(s)"; exit 1; fi
echo "precheck: clean; tools/check.sh --update next"
