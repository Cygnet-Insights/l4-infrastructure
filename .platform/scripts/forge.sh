#!/usr/bin/env bash
# generated — edit in custom/, not here
# How the scripts that write branch previews reach GitHub (preview.sh, sweep.sh). forge_branch DIR clones the branch
# into DIR, or makes it, holding its README alone, where it does not stand yet; forge_push DIR pushes DIR's commit to
# it; forge_state REPOSITORY PR prints a pull request's state on its source repository, open, closed or merged.
# GH_TOKEN, the delivery app's token over this repository, writes the branch; SOURCES_TOKEN, its token over the source
# repositories, reading their pull requests alone, reads the states.
set -euo pipefail

forge_remote() { printf 'https://github.com/%s.git' "$GITHUB_REPOSITORY"; }

forge_branch() {
  local dir="$1"
  gh auth setup-git
  if git ls-remote --exit-code "$(forge_remote)" refs/heads/previews >/dev/null 2>&1; then
    git clone --quiet --branch previews --single-branch "$(forge_remote)" "$dir"
    return
  fi
  git init --quiet -b previews "$dir"
  git -C "$dir" remote add origin "$(forge_remote)"
  printf '%s\n' "# Previews" "" "Each file names a pull request whose preview runs, and the image its build signed." \
    "CI writes and takes them away; Argo CD reads them. Nothing else belongs here." >"$dir/README.md"
  git -C "$dir" add README.md
  git -C "$dir" -c user.name=delivery -c user.email=delivery@users.noreply.example.com \
    commit --quiet -m "Start the previews branch"
}

forge_push() { git -C "$1" push --quiet origin HEAD:refs/heads/previews; }

forge_state() {
  GH_TOKEN="$SOURCES_TOKEN" gh api "repos/${1#*/}/pulls/$2" --jq 'if .merged then "merged" else .state end'
}
