#!/bin/sh
# Every check, as the pre-push hook runs it: each profile generated twice, byte-identical, valid against the schema and
# as locked (suites.lock); the captured tests met; the capabilities page current and the drift rules (lake exe docs);
# vendored files unedited; links and what they point at (cairn); the decisions log, regressions and anchors append-only.
# The generations run in parallel, all at once unless CHECK_JOBS limits them (measured on 16 cores: every generation
# at once 45 s, four at a time 62 s; the generators' own tasks share the cores well). A run that passes without --update on a clean worktree records the tree it passed on (out/passed.tree): the
# pre-push hook does not run it again for that tree.
set -e
cd "$(dirname "$0")/.."
clean() { [ -z "$(git status --porcelain 2>/dev/null)" ]; }
tree=""
if [ "$1" != "--update" ] && clean; then tree=$(git rev-parse 'HEAD^{tree}'); fi
rm -f out/passed.tree
lake build generate >/dev/null
mkdir -p out
# the oracle's memory cap (tools/watchdog.sh): a generator past it is killed, and the check fails naming it
sh tools/watchdog.sh $$ out/memory.log &
trap '[ -s out/memory.log ] && echo "the memory cap (out/memory.log):" && cat out/memory.log' EXIT
# the decimal arithmetic testcases (anchors), fetched once and pinned by checksum, never committed
[ -f .cache/gda/anchors.jsonl ] || tools/fetch-gda.sh >/dev/null
mkdir -p out
# Per-profile input hash: skip regenerating unchanged suites locally (CI and CHECK_FORCE=1 always regenerate all).
gen_base_hash=$(
  { find QuantitySpec spec -type f | LC_ALL=C sort; printf '%s\n' .cache/gda/anchors.jsonl lakefile.toml lake-manifest.json lean-toolchain; } |
  while IFS= read -r f; do [ -f "$f" ] && shasum -a 256 "$f"; done | shasum -a 256 | cut -d' ' -f1
)
default_jobs=4
[ -n "${CI:-}" ] && default_jobs=0
jobs="${CHECK_JOBS:-$default_jobs}"
to_gen=""
for p in profiles/*.json; do
  name=$(basename "$p" .json)
  ihash=$(printf '%s\n%s\n' "$gen_base_hash" "$(shasum -a 256 "$p" | cut -d' ' -f1)" | shasum -a 256 | cut -d' ' -f1)
  if [ -z "${CI:-}" ] && [ -z "${CHECK_FORCE:-}" ] && [ -f "out/$name.jsonl" ] && [ "$(cat "out/$name.input.sha256" 2>/dev/null || true)" = "$ihash" ]; then
    continue
  fi
  to_gen="${to_gen}${p} out/${name}.jsonl
${p} out/${name}.again.jsonl
"
done
if [ -n "$to_gen" ]; then
  printf '%s' "$to_gen" | xargs -P "$jobs" -n 2 sh -c '
    ./.lake/build/bin/generate "$0" "$1" > "$1.log" 2>&1 || { echo "$0: generation failed ($1.log):"; tail -5 "$1.log"; exit 255; }'
fi
for p in profiles/*.json; do
  name=$(basename "$p" .json)
  ihash=$(printf '%s\n%s\n' "$gen_base_hash" "$(shasum -a 256 "$p" | cut -d' ' -f1)" | shasum -a 256 | cut -d' ' -f1)
  if [ -f "out/$name.again.jsonl" ]; then
    cmp -s "out/$name.jsonl" "out/$name.again.jsonl" || { echo "$name: not deterministic"; exit 1; }
    rm "out/$name.again.jsonl"
    printf '%s\n' "$ihash" > "out/$name.input.sha256"
  fi
  echo "$name $(wc -l < "out/$name.jsonl" | tr -d ' ') cases $(shasum -a 256 "out/$name.jsonl" | cut -d' ' -f1)"
done
# every suite against the published schema
lake build validate >/dev/null
./.lake/build/bin/validate schema/case.schema.json $(for p in profiles/*.json; do echo "out/$(basename "$p" .json).jsonl"; done) >/dev/null
./.lake/build/bin/validate schema/regression.schema.json spec/regressions/operations.jsonl >/dev/null
# the suites are locked: a change of outcome is a new version (CHANGELOG.md); `tools/check.sh --update` relocks
version=$(sed -n 's/.*"spec": "\([^"]*\)".*/\1/p' spec/version.json)
{ printf '{\n  "spec": "%s",\n  "suites": {\n' "$version"
  first=1
  for p in profiles/*.json; do
    name=$(basename "$p" .json)
    [ $first = 1 ] || printf ',\n'
    first=0
    printf '    "%s": {"cases": %s, "sha256": "%s"}' "$name" "$(wc -l < "out/$name.jsonl" | tr -d ' ')" "$(shasum -a 256 "out/$name.jsonl" | cut -d' ' -f1)"
  done
  printf '\n  }\n}\n'; } > out/suites.lock
if [ "$1" = "--update" ]; then cp out/suites.lock suites.lock; fi
cmp -s out/suites.lock suites.lock || { echo "suites.lock: the suites changed (diff out/suites.lock suites.lock): record the decision in docs/decisions.md and CHANGELOG.md (a released version is bumped in spec/version.json first), then tools/check.sh --update"; exit 1; }
# the captured tests (spec/findings): pending ones are listed, a binding one not met fails
./.lake/build/bin/generate profiles/exact.json --findings
# the capabilities page is built from spec/ and the exact suite: the committed one must be current
lake build docs >/dev/null
./.lake/build/bin/docs out/exact.jsonl out/capabilities.md
cmp -s out/capabilities.md docs/capabilities.md || { echo "docs/capabilities.md is stale: run lake exe docs out/exact.jsonl docs/capabilities.md"; exit 1; }
# each drift rule is caught by its planted error (spec/rules.json), made in a copy of the repository
./.lake/build/bin/docs --rules out/exact.jsonl || { echo "a drift rule no longer catches its planted error, or is not catalogued (spec/rules.json)"; exit 1; }
# units-golden's operation cases (vendored, pinned) state the oracle's outcomes at decimal-amounts, their model:
# the two datasets cannot drift apart
./.lake/build/bin/generate profiles/exact.json --agree spec/golden-operations.jsonl decimal-amounts > out/agree.log 2>&1 || { echo "units-golden's operation cases disagree with the oracle (out/agree.log): fix the side that breaks the theory"; head -20 out/agree.log; exit 1; }
# vendored files are verbatim copies of their pinned origin (spec/vendored.json)
shasum -a 256 -c spec/vendored.sha256 >/dev/null 2>&1 || { echo "a vendored file was edited: copy it anew from its origin (spec/vendored.json)"; shasum -a 256 -c spec/vendored.sha256; exit 1; }
# links, heading anchors and what links point at (cairn, pinned); Node is required, never skipped
command -v npx >/dev/null || { echo "Node (npx) is required: cairn checks the links and what they point at"; exit 1; }
npx -y @sledorze/cairn@0.14.0 check --refs >out/cairn.log 2>&1 || { cat out/cairn.log; exit 1; }
# the decisions log is append-only: the committed entries are a prefix of the current file. The base is HEAD (before a
# commit, the hook), or CHECK_BASE (in CI, the commit before the push or the pull request's base)
base=${CHECK_BASE:-HEAD}
if git rev-parse "$base" >/dev/null 2>&1; then
  git show "$base:docs/decisions.md" | sed '/^<!-- dated record/,$d' > out/decisions.head
  head -c "$(wc -c < out/decisions.head | tr -d ' ')" docs/decisions.md | cmp -s - out/decisions.head || { echo "docs/decisions.md: a committed entry was changed; the log only grows"; exit 1; }
fi
# regressions and anchors are append-only: none of the committed ones may disappear or change
if git rev-parse "$base" >/dev/null 2>&1; then
  for f in spec/regressions/operations.jsonl spec/anchors/operations.jsonl; do
    git show "$base:$f" 2>/dev/null | while IFS= read -r line; do
      [ -z "$line" ] && continue
      grep -qxF "$line" "$f" || { echo "$f: an entry was removed or changed: $line"; exit 1; }
    done
  done
fi
if [ -s out/memory.log ]; then exit 1; fi
# passed on a clean tree, unchanged while it ran: recorded for the pre-push hook
if [ -n "$tree" ] && clean && [ "$(git rev-parse 'HEAD^{tree}')" = "$tree" ]; then echo "$tree" > out/passed.tree; fi
