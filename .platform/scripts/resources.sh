#!/usr/bin/env bash
# generated — edit in custom/, not here
# Writes what `make links ENV=<env>` prints into README.md's "Your resources", between that environment's own two
# lines, `<!-- env <env>: begin -->` and `<!-- env <env>: end -->`, which it adds at the section's end where they are
# missing. Nothing outside the section between README.md's two `yours` markers changes, and the section stays yours:
# add lines of your own there, and an upgrade keeps everything between the markers. Commit README.md afterwards.
# Usage: resources.sh ENV
set -euo pipefail
cd "$(dirname "$0")/../.."
if [[ $# -ne 1 || -z "$1" ]]; then
  awk 'NR > 1 && /^# generated / { next } NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "$0" >&2
  exit 2
fi
resources_env="$1"
resources_work="$(mktemp -d)"
trap 'rm -rf "$resources_work"' EXIT
if ! grep -qxF '<!-- yours: begin -->' README.md || ! grep -qxF '<!-- yours: end -->' README.md; then
  echo "resources: README.md has no section between its two yours markers; take them back from the last render" >&2
  exit 2
fi
.platform/scripts/setup.sh "Bringing up \`$resources_env\`|Your resources" >"$resources_work/links"
awk -v env="$resources_env" -v links="$resources_work/links" '
  function block(line) {
    print "<!-- env " env ": begin -->"
    while ((getline line < links) > 0) print line
    close(links)
    print ""
    print "<!-- env " env ": end -->"
    written = 1
  }
  state == 0 { print; if ($0 == "<!-- yours: begin -->") state = 1; next }
  state == 1 && $0 == "<!-- env " env ": begin -->" { block(); state = 2; next }
  state == 2 && $0 == "<!-- yours: end -->" { state = 3; print; next }
  state == 2 { if ($0 == "<!-- env " env ": end -->") state = 1; next }
  state == 1 && $0 == "<!-- yours: end -->" { if (!written) block(); state = 3 }
  { print }
' README.md >"$resources_work/README.md"
cat "$resources_work/README.md" >README.md
echo "resources: README.md's \"Your resources\" lists $resources_env's; commit it" >&2
