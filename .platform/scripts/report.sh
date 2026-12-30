#!/usr/bin/env bash
# generated — edit in custom/, not here
# How the checks report under GitHub Actions: a finding is also an annotation on the file it concerns, and each app's
# output a group; elsewhere each goes to stderr as a line. Sourced by checks.sh beside it.
set -euo pipefail

finding() {
  if [[ "${GITHUB_ACTIONS:-}" == true ]]; then echo "::error file=$1::$2"; else echo "$1: $2" >&2; fi
}

group() {
  if [[ "${GITHUB_ACTIONS:-}" == true ]]; then echo "::group::$1"; else echo "-- $1" >&2; fi
}

ungroup() {
  [[ "${GITHUB_ACTIONS:-}" != true ]] || echo "::endgroup::"
}
