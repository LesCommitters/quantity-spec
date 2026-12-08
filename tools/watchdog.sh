#!/bin/sh
# The oracle's memory cap: while the process $1 runs, any generator past SPEC_MEMORY_KB resident (3 GB by default) is
# killed and named in $2. Exact values can grow without bound (a power of a huge amount): a generation past the cap is
# a slow path to find, not a machine to exhaust. macOS has no address-space limit (ulimit -v), so the cap is watched.
limit=${SPEC_MEMORY_KB:-3000000}
: > "$2"
while kill -0 "$1" 2>/dev/null; do
  ps -axo pid=,rss=,command= | awk -v limit="$limit" '/bin\/generate/ && $2 > limit {print $1, $2}' |
    while read -r pid rss; do
      echo "a generator killed at ${rss} KB resident, past the cap of ${limit} KB: $(ps -o command= -p "$pid")" >> "$2"
      kill -9 "$pid" 2>/dev/null
    done
  sleep 2
done
