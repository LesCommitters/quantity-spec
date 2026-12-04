#!/bin/sh
# Builds the release assets: each profile's suite, gzipped without a name or time (deterministic), and SHA256SUMS of
# the uncompressed suites, which must match suites.lock. Run tools/check.sh first.
set -e
cd "$(dirname "$0")/.."
mkdir -p dist
rm -f dist/*.jsonl.gz dist/SHA256SUMS
for p in profiles/*.json; do
  name=$(basename "$p" .json)
  gzip -n -9 -c "out/$name.jsonl" > "dist/$name.jsonl.gz"
  echo "$(shasum -a 256 "out/$name.jsonl" | cut -d' ' -f1)  $name.jsonl" >> dist/SHA256SUMS
done
while read -r line; do
  sum=$(echo "$line" | cut -d' ' -f1); name=$(echo "$line" | awk '{print $2}')
  grep -q "\"$(basename "$name" .jsonl)\": {\"cases\": [0-9]*, \"sha256\": \"$sum\"}" suites.lock || { echo "$name: not the locked suite"; exit 1; }
done < dist/SHA256SUMS
echo "dist/: $(ls dist | wc -l | tr -d ' ') files, matching suites.lock"
