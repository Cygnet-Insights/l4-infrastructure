#!/usr/bin/env bash
# generated — edit in custom/, not here
# Runs steps of docs/SETUP.md as they are written, so each command lives in one place: the Makefile's setup targets
# call this, and `make help` lists them. Every selection runs from the repository's root, in this one bash session,
# in the order given:
#   "SECTION"               every step of a section, a "## " heading of docs/SETUP.md
#   "SECTION|STEP"          one step, a "### " heading within it
#   "SECTION|FROM.."        from that step to the section's end
#   "SECTION|..UNTIL"       up to that step, without it
#   "SECTION|FROM..UNTIL"   from one step up to another, without it
# --strict (the default) runs each block in this session, stopping at the first that fails, as a person running
# them in one shell would; --tolerant runs each block in a bash of its own and carries on past one that fails, failing
# at the end, as the removals are written to run again after a partial one. Either applies to the selections after it.
# --exec "COMMAND" runs a command in the same session once the selections before it have run, and --then "TEXT" is
# printed at the end, the next thing to do. A step of prose alone, something a person does in a browser or an editor,
# is printed, and the run carries on; where SETUP_HANDLER names a command, it is called instead with the step's name
# and its section, and the run stops if it fails. Each name this script sets starts with setup_, so the blocks, which
# share its session, keep their own.
# Usage: setup.sh [--strict | --tolerant] SELECTION... [--exec COMMAND] [--then TEXT]
set -euo pipefail
cd "$(dirname "$0")/../.."
setup_guide=docs/SETUP.md
setup_work="$(mktemp -d)"
trap 'rm -rf "$setup_work"' EXIT
setup_mode=strict
setup_failed=""
setup_then=""
setup_count=0

setup_steps() {
  awk -v want="## $1" -v dir="$2" '
    function finish(i) {
      if (step == "") return
      if (blocks == 0) print "own\t" step "\t" dir "/" count ".prose"
      for (i = 1; i <= blocks; i++) print "run\t" step "\t" files[i]
      step = ""; blocks = 0
    }
    /^## / { if (inside) finish(); inside = ($0 == want); if (inside) found = 1; next }
    !inside { next }
    capture && /^```$/ { capture = 0; close(files[blocks]); next }
    capture { print > files[blocks]; next }
    /^### / { finish(); step = substr($0, 5); count++; printf "" > (dir "/" count ".prose"); next }
    /^```sh$/ {
      if (step == "") { print "setup: a block outside a step in " want > "/dev/stderr"; failed = 1; exit }
      blocks++; files[blocks] = dir "/" count "." blocks ".sh"; printf "" > files[blocks]; capture = 1; next
    }
    step != "" && !capture { print > (dir "/" count ".prose") }
    END {
      if (failed) exit 2
      if (inside) finish()
      if (!found) { print "setup: docs/SETUP.md has no section " want > "/dev/stderr"; exit 2 }
    }
  ' "$setup_guide"
}

setup_prose() {
  if [[ -n "${SETUP_HANDLER:-}" ]]; then
    "$SETUP_HANDLER" "$1" "$2"
    return
  fi
  echo "-- $1, yours to do (docs/SETUP.md, $2):" >&2
  grep -v '^[[:space:]]*$' "$3" | sed 's/^/   /' >&2 || true
}

setup_block() {
  echo "-- $2: $1" >&2
  if [[ "$setup_mode" == strict ]]; then
    # shellcheck source=/dev/null # a block of docs/SETUP.md, run in this session as a person runs it
    source "$3"
  elif ! bash -euo pipefail "$3"; then
    setup_failed="$setup_failed, $1"
  fi
}

setup_select() {
  local setup_section="${1%%|*}" setup_pick="" setup_from="" setup_until="" setup_bound
  local setup_kind setup_step setup_file setup_list setup_started=1 setup_matched=0
  [[ "$1" != *"|"* ]] || setup_pick="${1#*|}"
  if [[ "$setup_pick" == *..* ]]; then
    setup_from="${setup_pick%%..*}"
    setup_until="${setup_pick#*..}"
    [[ -z "$setup_from" ]] || setup_started=0
  fi
  setup_count=$((setup_count + 1))
  mkdir -p "$setup_work/$setup_count"
  setup_list="$(setup_steps "$setup_section" "$setup_work/$setup_count")"
  for setup_bound in "$setup_from" "$setup_until"; do
    [[ -z "$setup_bound" ]] || awk -F '\t' -v want="$setup_bound" '$2 == want { found = 1 } END { exit !found }' \
      <<<"$setup_list" || { echo "setup: docs/SETUP.md has no step $setup_bound in $setup_section" >&2; exit 2; }
  done
  while IFS="$(printf '\t')" read -r setup_kind setup_step setup_file <&3; do
    [[ -n "$setup_step" ]] || continue
    if [[ -n "$setup_until" && "$setup_step" == "$setup_until" ]]; then break; fi
    if [[ -n "$setup_from" && "$setup_step" == "$setup_from" ]]; then setup_started=1; fi
    [[ "$setup_started" == 1 ]] || continue
    if [[ -n "$setup_pick" && "$setup_pick" != *..* && "$setup_step" != "$setup_pick" ]]; then continue; fi
    setup_matched=1
    if [[ "$setup_kind" == own ]]; then
      setup_prose "$setup_step" "$setup_section" "$setup_file"
    else
      setup_block "$setup_step" "$setup_section" "$setup_file"
    fi
  done 3<<<"$setup_list"
  [[ "$setup_matched" == 1 ]] || { echo "setup: docs/SETUP.md has no step ${setup_pick:-at all} in $setup_section" >&2; exit 2; }
}

[[ $# -gt 0 ]] || { awk 'NR > 1 && /^# generated / { next } NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "$0" >&2; exit 2; }
while [[ $# -gt 0 ]]; do
  case "$1" in
    --strict) setup_mode=strict ;;
    --tolerant) setup_mode=tolerant ;;
    --exec) shift; eval "$1" ;;
    --then) shift; setup_then="$1" ;;
    *) setup_select "$1" ;;
  esac
  shift
done
if [[ -n "$setup_failed" ]]; then
  echo "setup: these steps failed: ${setup_failed#, }; run the same target again once each is fixed" >&2
  exit 1
fi
[[ -z "$setup_then" ]] || echo "-- next: $setup_then" >&2
