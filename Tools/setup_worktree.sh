#!/bin/bash
# Prepares a fresh git worktree of this repo so it can build: copies the ignored/generated
# inputs (Pods, Prism) from the main checkout. Usage: Tools/setup_worktree.sh <main-checkout>
set -euo pipefail
MAIN=${1:?usage: setup_worktree.sh <main-checkout-dir>}
cd "$(dirname "$0")/.."
mkdir -p Dependency/prism MacDown/Resources/Prism
rsync -a "$MAIN/Pods/" Pods/
rsync -a "$MAIN/Dependency/prism/" Dependency/prism/
rsync -a "$MAIN/MacDown/Resources/Prism/" MacDown/Resources/Prism/
echo "worktree ready: $(pwd)"
