#!/bin/bash
# Picks the version to build, and says whether there is anything to do.
# The scheduled run builds only a release that wasn't sent yet, or one sent 50 days ago: TestFlight's builds stop working after 90.
set -euo pipefail
[ -n "$VERSION" ] || VERSION=$(gh api repos/Suwayomi/Suwayomi-Tsumiru/releases/latest --jq .tag_name)
[[ "$VERSION" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "::error::Not a version: $VERSION"; exit 1; }
go=true
if [ "$BY_HAND" != true ]; then
  read -r day sent < <(tail -n 1 scripts/testflight/sent.txt)
  age=$(( ($(date -u +%s) - $(date -u -d "$day" +%s)) / 86400 ))
  if [ "$sent" = "$VERSION" ] && [ "$age" -lt 50 ]; then go=false; fi
fi
echo "version=$VERSION" >> "$GITHUB_OUTPUT"
echo "go=$go" >> "$GITHUB_OUTPUT"
echo "Tsumiru $VERSION, build it: $go" | tee -a "$GITHUB_STEP_SUMMARY"
