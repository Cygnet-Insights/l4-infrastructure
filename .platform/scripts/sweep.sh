#!/usr/bin/env bash
# generated — edit in custom/, not here
# Takes away every preview whose pull request is closed or merged, on branch previews, then pings each environment's
# previews check: a copy whose pull request's close never reached CI goes here, within a day. The CI system's forge.sh
# reads each pull request's state and pushes the branch, again on top of a push another preview beat it to. The check's
# URL is HEARTBEAT_<ENV>_PREVIEWS, a secret of the CI system's, never in Git; a sweep that failed pings nothing, so the
# check pages.
# Usage: ENVIRONMENTS="…" HEARTBEAT_<ENV>_PREVIEWS=… sweep.sh
set -euo pipefail
# shellcheck source=/dev/null
source .platform/scripts/forge.sh

: "${ENVIRONMENTS:?}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
swept=0
for attempt in 1 2 3 4 5; do
  rm -rf "$work/previews"
  forge_branch "$work/previews"
  swept=0
  while IFS= read -r file; do
    repository="$(yq -r '.source' "$work/previews/$file")"
    pr="$(yq -r '.pr' "$work/previews/$file")"
    state="$(forge_state "$repository" "$pr")"
    if [[ "$state" != open ]]; then
      git -C "$work/previews" rm --quiet "$file"
      swept=$((swept + 1))
    fi
  done < <(cd "$work/previews" && find . -mindepth 3 -maxdepth 3 -name '*.yaml' | sed 's#^\./##' | LC_ALL=C sort)
  if ((swept == 0)); then
    break
  fi
  git -C "$work/previews" -c user.name=delivery -c user.email=delivery@users.noreply.example.com \
    commit --quiet -m "Sweep $swept preview(s) whose pull requests are closed"
  if forge_push "$work/previews"; then
    break
  fi
  if ((attempt == 5)); then
    echo "sweep: the branch previews moved under every push; nothing is pinged" >&2
    exit 1
  fi
  sleep $((attempt * 3))
done
echo "sweep: took $swept closed pull request(s)' previews away"
for env in $ENVIRONMENTS; do
  name="HEARTBEAT_$(printf '%s' "$env" | tr '[:lower:]-' '[:upper:]_')_PREVIEWS"
  url="${!name:-}"
  [[ "$url" == https://* ]] || { echo "sweep: no $name, the check's URL, to ping; set it as docs/SETUP.md says" >&2; exit 1; }
  curl -fsS --retry 3 --max-time 30 -o /dev/null "$url"
done
