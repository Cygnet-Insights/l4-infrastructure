#!/usr/bin/env bash
# generated — edit in custom/, not here
# The checks every pull request to this repository runs, the same on a person's machine as in CI, which calls them
# through the Makefile: validate (every OpenTofu root), apps (each app renders, its objects valid and of the kinds Argo
# CD's projects admit, and both the platform's policy and each environment's admission policy admit them), vendored
# (no generated file edited or removed, none added to the platform's folders, and a missing or unreadable list of them
# fails; changes belong in custom/, and the lines between README.md's two yours markers are yours, so they never count)
# and secrets (no secret in the history), or all four, each in a process of its own, so one failure stops it as it
# does in CI. Each names the tool it needs where one is missing.
# How a finding and each app's output are reported is the CI system's, in report.sh beside this script.
# Usage: checks.sh validate|apps|vendored|secrets|all
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=/dev/null
source .platform/scripts/report.sh
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

needs() {
  local tool
  for tool in "$@"; do
    command -v "$tool" >/dev/null || { echo "checks: install $tool, which this check runs" >&2; exit 2; }
  done
}

sha() {
  if command -v sha256sum >/dev/null; then sha256sum "$@"; else shasum -a 256 "$@"; fi
}

digest() {
  if [[ "$2" == true ]]; then
    awk -v begin='<!-- yours: begin -->' -v end='<!-- yours: end -->' '
      state == 1 && $0 == end { state = 2; held = "" }
      state == 1 { held = held $0 "\n"; next }
      { print }
      state == 0 && $0 == begin { state = 1 }
      END { if (state == 1) printf "%s", held }
    ' "$1" | sha | cut -d' ' -f1
  else
    sha "$1" | cut -d' ' -f1
  fi
}

validate() {
  local root
  needs tofu
  for root in tofu/envs/*/*/; do
    tofu -chdir="$root" init -backend=false -input=false -lockfile=readonly >/dev/null
    tofu -chdir="$root" validate -no-color
  done
}

# The ValidatingPolicies an environment's Kyverno admits pods by, rendered as Argo CD renders its policy service: the
# chart, its value files in order, then the values the Application sets, keeping those documents alone; none where the
# environment runs no policy service.
policies() {
  local app file values=()
  app="$(grep -l '^    path: charts/platform-services/policy/policy$' "gitops/envs/$1/root/"*.yaml 2>/dev/null | head -n 1 || true)"
  [[ -n "$app" ]] || return 0
  while IFS= read -r file; do
    file="${file#\$values/}"
    if [[ -f "$file" ]]; then values+=(-f "$file"); fi
  done < <(yq '.spec.sources[] | select(.path == "charts/platform-services/policy/policy") | .helm.valueFiles[]' "$app")
  yq '.spec.sources[] | select(.path == "charts/platform-services/policy/policy") | .helm.valuesObject' "$app" >"$work/values.yaml"
  helm template policy charts/platform-services/policy/policy --kube-version 1.36.8 ${values[@]+"${values[@]}"} -f "$work/values.yaml" |
    awk 'function flush() { if (doc ~ /\nkind: ValidatingPolicy\n/) printf "---%s", doc; doc = "\n" }
      BEGIN { doc = "\n" } /^---$/ { flush(); next } { doc = doc $0 "\n" } END { flush() }'
}

# Each app's objects against the policies of every environment it runs in: a Deny refuses them; a finding of a
# policy that only audits, as the standard profile's floor does, is a warning. An environment the policy service runs
# on, its own or its host's, without its policies judged nothing, so it fails.
admitted() {
  local env ok=0
  for env in "$@"; do
    if [[ ! -s "$work/policies-$env.yaml" ]]; then
      [[ -z "$policed" ]] || { echo "no admission policies for $env, so nothing judged its objects" >&2; ok=1; }
      continue
    fi
    kyverno apply "$work/policies-$env.yaml" --resource "$work/objects.yaml" --audit-warn --remove-color || ok=1
  done
  return "$ok"
}

apps() {
  local dir app env guest envs=() bad=0
  policed=""
  needs kustomize helm kubeconform conftest
  for env in gitops/envs/*/; do
    env="$(basename "$env")"
    envs+=("$env")
    if grep -q -l '^    path: charts/platform-services/policy/policy$' "gitops/envs/$env/root/"*.yaml 2>/dev/null; then
      needs kyverno yq
      policies "$env" >"$work/policies-$env.yaml"
      policed=yes
    fi
  done
  for env in ${envs[@]+"${envs[@]}"}; do
    [[ -s "$work/policies-$env.yaml" ]] || continue
    while IFS= read -r guest; do
      cp "$work/policies-$env.yaml" "$work/policies-$guest.yaml"
    done < <(sed -n 's|^- "\{0,1\}\.\./\.\./\([a-z0-9-]*\)/root"\{0,1\}$|\1|p' "gitops/envs/$env/root/kustomization.yaml")
  done
  for dir in gitops/envs/*/apps/*/ custom/gitops/apps/*/; do
    [[ -d "$dir" ]] || continue
    dir="${dir%/}"
    app="$dir/kustomization.yaml"
    group "$dir"
    if ! kustomize build --enable-helm --load-restrictor LoadRestrictionsNone --helm-kube-version 1.36.8 "$dir" \
      >"$work/objects.yaml"; then
      finding "$app" "$dir does not build"
      bad=1
    elif ! kubeconform -strict -summary \
      -schema-location '.platform/schemas/core/{{.ResourceKind}}{{.KindSuffix}}.json' \
      -schema-location '.platform/schemas/crds/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json' \
      "$work/objects.yaml"; then
      finding "$app" "$dir renders objects that are not valid, or of a kind Argo CD's projects do not admit"
      bad=1
    elif ! conftest test --no-color --all-namespaces --policy .platform/policy "$work/objects.yaml"; then
      finding "$app" "$dir renders objects the platform's policy denies"
      bad=1
    elif [[ "$dir" == gitops/envs/* ]] && ! admitted "$(cut -d/ -f3 <<<"$dir")"; then
      finding "$app" "$dir renders objects the environment's admission policy refuses"
      bad=1
    elif [[ "$dir" == custom/* ]] && ! admitted ${envs[@]+"${envs[@]}"}; then
      finding "$app" "$dir renders objects an environment's admission policy refuses"
      bad=1
    fi
    ungroup
  done
  return "$bad"
}

tree() {
  (cd "$1" && find . -type f | sed 's|^\./||' | LC_ALL=C sort | while IFS= read -r file; do
    printf '%s\0%s\n' "$file" "$(sha "$file" | cut -d' ' -f1)"
  done) | sha | cut -d' ' -f1
}

# Every file in the folders the platform generates (charts/, gitops/platform/, each environment's gitops root, .platform/
# and tofu/), sorted: the repository's own, tracked or not yet but never ignored, or, outside a git checkout, the tree's.
held() {
  if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    git ls-files --cached --others --exclude-standard -- charts gitops .platform tofu
  else
    find charts gitops .platform tofu -type f 2>/dev/null
  fi | grep -E '^(charts|gitops/platform|\.platform|tofu)/|^gitops/envs/[^/]+/root/' | LC_ALL=C sort
}

vendored() {
  local module want file region bad=0
  needs jq
  jq -r '.modules[] | [.module, .sha256] | @tsv' tofu/modules.lock.json >"$work/modules.tsv"
  jq -r '.files | to_entries[] | select(.value.seed != true) | [.key, .value.sha256, (.value.region // false)] | @tsv' \
    .platform/manifest.json >"$work/files.tsv"
  jq -r '.files | keys[]' .platform/manifest.json | LC_ALL=C sort >"$work/named"
  if [[ ! -s "$work/modules.tsv" || ! -s "$work/files.tsv" ]]; then
    finding .platform/manifest.json "the generated files' list or the modules' is empty, so nothing could be checked; restore them from git"
    return 1
  fi
  while IFS="$(printf '\t')" read -r module want; do
    if [[ "sha256:$(tree "tofu/modules/$module/src")" != "$want" ]]; then
      finding tofu/modules.lock.json "tofu/modules/$module was edited; put changes in custom/tofu/envs/<env> (README.md, Your own changes)"
      bad=1
    fi
  done <"$work/modules.tsv"
  while IFS="$(printf '\t')" read -r file want region; do
    if [[ ! -f "$file" || "sha256:$(digest "$file" "$region")" != "$want" ]] ||
      [[ "$region" == true && -n "$(tail -c 1 "$file")" ]]; then
      finding "$file" "$file was edited or removed; it is generated, so put changes in custom/ (README.md, Your own changes)"
      bad=1
    fi
  done <"$work/files.tsv"
  held >"$work/held"
  while IFS= read -r file; do
    [[ "$file" != .platform/manifest.json ]] || continue
    finding "$file" "$file was added where the generated files live, which the platform applies as its own; put your own in custom/ (README.md, Your own changes)"
    bad=1
  done < <(LC_ALL=C comm -23 "$work/held" "$work/named")
  return "$bad"
}

secrets() {
  needs gitleaks
  gitleaks git --no-banner --redact --exit-code 1 .
}

case "${1:-}" in
  validate | apps | vendored | secrets) "$1" ;;
  all)
    bad=0
    for check in validate apps vendored secrets; do bash "$0" "$check" || bad=1; done
    exit "$bad"
    ;;
  *) awk 'NR > 1 && /^# generated / { next } NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "$0" >&2; exit 2 ;;
esac
