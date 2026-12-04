#!/bin/sh
# Points git at the repository's hooks (.githooks): pre-push runs cairn and tools/check.sh.
set -e
cd "$(dirname "$0")/.."
git config core.hooksPath .githooks
echo "hooks: .githooks (pre-push: cairn, then tools/check.sh)"
