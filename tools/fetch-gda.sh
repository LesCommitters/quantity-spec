#!/bin/sh
# Mike Cowlishaw's General Decimal Arithmetic testcases (decTest 2.62), pinned by checksum, converted to anchors in
# .cache/gda/anchors.jsonl. Copyright Mike Cowlishaw and IBM, all rights reserved: fetched, never committed.
set -e
cd "$(dirname "$0")/.."
url=https://speleotrove.com/decimal/dectest.zip
sum=b70a224cd52e82b7a8150aedac5efa2d0cb3941696fd829bdbe674f9f65c3926
dir=.cache/gda
mkdir -p "$dir"
if [ ! -f "$dir/dectest.zip" ]; then curl -sSfL -o "$dir/dectest.zip" "$url"; fi
echo "$sum  $dir/dectest.zip" | shasum -a 256 -c - >/dev/null || { echo "dectest.zip: checksum differs from the pinned one"; exit 1; }
rm -rf "$dir/files" && unzip -oq "$dir/dectest.zip" -d "$dir/files"
lake build gda >/dev/null
./.lake/build/bin/gda "$dir/files" "$dir/anchors.jsonl"
