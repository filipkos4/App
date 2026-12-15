#!/bin/bash
set -euo pipefail
git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git add -f -- "$@"
git commit -m "Save Luma 2.1 $1"
git push origin HEAD:refs/heads/ios-build-v2.1
