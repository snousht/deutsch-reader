#!/usr/bin/env bash
# Waits for the Test workflow (.github/workflows/test.yml) to report on a pushed commit, then
# prints the result. Uses plain git only: the workflow force-pushes its result to
# ci-result/<branch with / replaced by ->.
#
# Usage (from the repo, after pushing):
#   scripts/ci-wait.sh                 # current branch, its pushed head
#   scripts/ci-wait.sh wip/topic       # that branch's pushed head
#   scripts/ci-wait.sh wip/topic <sha> # a specific commit
# Exit code: 0 green, 1 red, 2 can't fetch the branch, 3 no result in time.
# A run takes a few minutes; from a Claude session run this in the background.
# Env: CI_WAIT_TIMEOUT (seconds, default 900).

set -u
# Fetch into a ref of our own: FETCH_HEAD is shared, and another session fetching in the same
# checkout can overwrite it between our fetch and our read.
fetch_to() { git fetch -q origin "+refs/heads/$1:refs/remotes/origin/$1"; }
branch="${1:-$(git rev-parse --abbrev-ref HEAD)}"
if ! fetch_to "$branch"; then
  echo "Can't fetch origin/$branch. Has it been pushed?"
  exit 2
fi
sha="${2:-$(git rev-parse "origin/$branch")}"
ref="ci-result/$(printf '%s' "$branch" | tr '/' '-')"
timeout="${CI_WAIT_TIMEOUT:-900}"
interval=20
waited=0

echo "Waiting for the Test workflow on $branch at ${sha:0:7} (result branch $ref)..."
while :; do
  if fetch_to "$ref" 2>/dev/null; then
    res=$(git rev-parse "origin/$ref")
    if git show "$res:RESULT.txt" 2>/dev/null | grep -q "^commit: $sha"; then
      break
    fi
  fi
  if [ "$waited" -ge "$timeout" ]; then
    echo "No result for ${sha:0:7} after ${timeout}s."
    echo "Possible reasons: a newer push cancelled this run; the push didn't touch app/** or the"
    echo "workflow file (the Test workflow only runs for those); or the run is still queued."
    exit 3
  fi
  sleep "$interval"
  waited=$((waited + interval))
done

echo
git show "$res:RESULT.txt"
if git show "$res:RESULT.txt" | grep -q '^status: PASS'; then
  echo
  echo "GREEN. Safe to merge to main."
  exit 0
fi

echo
echo "RED. Analyzer errors and warnings:"
git show "$res:analyze.txt" | grep -E '^ *(error|warning) ' || echo "  (none)"
if git show "$res:RESULT.txt" | grep -q '^steps: .*test failure'; then
  echo
  echo "Failing tests (test log without the passing lines):"
  git show "$res:failures.txt"
else
  echo
  echo "Tests passed or didn't run (see the steps line above)."
fi
echo
echo "Full logs: git show $res:test.txt   and   git show $res:analyze.txt"
exit 1
