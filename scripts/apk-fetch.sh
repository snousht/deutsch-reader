#!/usr/bin/env bash
# Waits for the Build APK workflow (.github/workflows/build-apk.yml) to publish the APK for a pushed
# commit, then writes it to a file. Plain git only: main's APK is on the `apk` branch, and a
# wip/<topic> branch's APK is on `apk-wip/<topic>`. BUILT_FROM.txt there names the source commit.
#
# Usage (from the repo, after pushing):
#   scripts/apk-fetch.sh wip/topic [out.apk]        # that branch's pushed head
#   scripts/apk-fetch.sh main [out.apk]
# Exit code: 0 written, 2 can't fetch the branch, 3 no APK in time.
# A build takes about 6 minutes; from a Claude session run this in the background.
# Env: APK_WAIT_TIMEOUT (seconds, default 1200).

set -u
# Fetch into a ref of our own: FETCH_HEAD is shared, and another session fetching in the same
# checkout can overwrite it between our fetch and our read.
fetch_to() { git fetch -q origin "+refs/heads/$1:refs/remotes/origin/$1"; }
branch="${1:?branch, e.g. wip/topic}"
out="${2:-deutsch.apk}"
if ! fetch_to "$branch"; then
  echo "Can't fetch origin/$branch. Has it been pushed?"
  exit 2
fi
sha=$(git rev-parse "origin/$branch")
if [ "$branch" = main ]; then ref=apk; else ref="apk-$branch"; fi
timeout="${APK_WAIT_TIMEOUT:-1200}"
interval=30
waited=0

echo "Waiting for the APK of $branch at ${sha:0:7} (branch $ref)..."
while :; do
  if fetch_to "$ref" 2>/dev/null && git show "origin/$ref:BUILT_FROM.txt" 2>/dev/null | grep -q "$sha"; then
    break
  fi
  if [ "$waited" -ge "$timeout" ]; then
    echo "No APK for ${sha:0:7} after ${timeout}s."
    echo "Possible reasons: the build failed or was cancelled by a newer push; the push didn't touch"
    echo "app/** or the workflow file (the build only runs for those); or the run is still queued."
    exit 3
  fi
  sleep "$interval"
  waited=$((waited + interval))
done

git show "origin/$ref:deutsch.apk" > "$out"
echo "Wrote $out ($(wc -c < "$out") bytes), built from ${sha:0:7}."
