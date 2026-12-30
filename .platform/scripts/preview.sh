#!/usr/bin/env bash
# generated — edit in custom/, not here
# Writes or takes away a pull request's previews, on branch previews, which Argo CD reads and the delivery identity
# alone pushes: for each environment of ENVIRONMENTS, the file <env>/<WORKLOAD>/<PR>.yaml naming the source repository,
# the pull request, the commit built and the digest its build signed (STATE open), or none (STATE closed). The CI
# system's forge.sh clones and pushes the branch; one that does not stand yet is made, holding its README alone. A
# push another preview beat to the branch is made again on top of it, a few times.
# Usage: WORKLOAD=… PR=… STATE=open|closed SOURCE=… REF=… DIGEST=… ENVIRONMENTS="…" preview.sh
set -euo pipefail
# shellcheck source=/dev/null
source .platform/scripts/forge.sh

: "${WORKLOAD:?}" "${PR:?}" "${STATE:?}" "${ENVIRONMENTS:?}"
[[ "$PR" =~ ^[0-9]+$ ]] || { echo "preview: $PR is no pull request's number" >&2; exit 2; }
case "$STATE" in
  open)
    : "${SOURCE:?}" "${REF:?}" "${DIGEST:?}"
    [[ "$DIGEST" =~ ^sha256:[0-9a-f]{64}$ ]] || { echo "preview: $DIGEST is no digest" >&2; exit 2; }
    ;;
  closed) ;;
  *) echo "preview: STATE is open or closed, not $STATE" >&2; exit 2 ;;
esac

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
for attempt in 1 2 3 4 5; do
  rm -rf "$work/previews"
  forge_branch "$work/previews"
  for env in $ENVIRONMENTS; do
    file="$work/previews/$env/$WORKLOAD/$PR.yaml"
    if [[ "$STATE" == open ]]; then
      mkdir -p "$(dirname "$file")"
      yq -n '.source = strenv(SOURCE) | .pr = strenv(PR) | .ref = strenv(REF) | .digest = strenv(DIGEST)' >"$file"
    else
      rm -f "$file"
    fi
  done
  git -C "$work/previews" add -A
  if git -C "$work/previews" diff --cached --quiet; then
    echo "preview: $WORKLOAD's preview of pull request $PR is already $STATE"
    exit 0
  fi
  git -C "$work/previews" -c user.name=delivery -c user.email=delivery@users.noreply.example.com \
    commit --quiet -m "Preview $WORKLOAD for pull request $PR: $STATE"
  if forge_push "$work/previews"; then
    echo "preview: $WORKLOAD's preview of pull request $PR is $STATE in $ENVIRONMENTS"
    exit 0
  fi
  sleep $((attempt * 3))
done
echo "preview: the branch previews moved under every push; run it again" >&2
exit 1
