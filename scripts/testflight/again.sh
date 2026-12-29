#!/bin/bash
# GitHub drops a job after 15 minutes without a free Mac. This starts such a job again and keeps what the run already built.
# A job that failed for another reason, or that a person cancelled, is left alone.
set -euo pipefail
runs=repos/$GITHUB_REPOSITORY/actions
last=$(gh api "$runs/workflows/testflight.yml/runs?per_page=1" --jq '.workflow_runs[0]')
id=$(jq -r .id <<< "$last")
# The built app is kept for a day.
if ! jq -e '.status == "completed" and .run_attempt < 30 and (now - (.created_at | fromdate)) < 72000' <<< "$last" > /dev/null; then
  echo "Nothing to start again."; exit 0
fi
jobs=$(gh api "$runs/runs/$id/jobs" --jq '.jobs[] | select(.conclusion == "cancelled" and (.runner_name // "") == "") | .id')
no_mac=false
for job in $jobs; do
  notes=$(gh api "repos/$GITHUB_REPOSITORY/check-runs/$job/annotations" --jq '.[].message')
  [[ "$notes" != *"not acquired by Runner"* ]] || no_mac=true
done
if [ "$no_mac" = false ]; then echo "Nothing to start again."; exit 0; fi
echo "Run $id got no Mac."
[ "${DRY:-}" = true ] || gh api -X POST "$runs/runs/$id/rerun-failed-jobs" > /dev/null
echo "Started again."
