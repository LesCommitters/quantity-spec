#!/bin/sh
# Builds the generator, generates every profile twice and requires byte-identical output; prints each suite's hash.
set -e
cd "$(dirname "$0")/.."
lake build generate >/dev/null
mkdir -p out
for p in profiles/*.json; do
  name=$(basename "$p" .json)
  ./.lake/build/bin/generate "$p" "out/$name.jsonl" >/dev/null
  ./.lake/build/bin/generate "$p" "out/$name.again.jsonl" >/dev/null
  cmp -s "out/$name.jsonl" "out/$name.again.jsonl" || { echo "$name: not deterministic"; exit 1; }
  rm "out/$name.again.jsonl"
  echo "$name $(wc -l < "out/$name.jsonl" | tr -d ' ') cases $(shasum -a 256 "out/$name.jsonl" | cut -d' ' -f1)"
done
# the regressions are append-only: none of the committed ones may disappear or change
if git rev-parse HEAD >/dev/null 2>&1; then
  git show HEAD:spec/regressions/operations.jsonl 2>/dev/null | while IFS= read -r line; do
    [ -z "$line" ] && continue
    grep -qxF "$line" spec/regressions/operations.jsonl || { echo "a regression was removed or changed: $line"; exit 1; }
  done
fi
