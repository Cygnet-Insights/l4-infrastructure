#!/usr/bin/env bash
# generated — edit in custom/, not here
# Writes what `make links ENV=<env>` prints into README.md's "Your resources", between that environment's own two
# lines, `<!-- env <env>: begin -->` and `<!-- env <env>: end -->`, which it adds at the section's end where they are
# missing; what was between them is replaced, so lines of your own go outside every environment's two lines, where
# each run and each upgrade keep them. A begin line whose end line is gone, before the next environment's or the
# section's end, is refused with nothing changed, since writing there would drop what follows. Nothing outside the
# section between README.md's two `yours` markers changes. Commit README.md afterwards.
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
if ! awk -v env="$resources_env" '
  $0 == "<!-- yours: begin -->" { inside = 1; next }
  inside && $0 == "<!-- yours: end -->" { if (open) bad = 1; inside = 0; next }
  inside && $0 == "<!-- env " env ": begin -->" { if (open) bad = 1; open = 1; next }
  inside && open && $0 ~ /^<!-- env .*: begin -->$/ { bad = 1; open = 0; next }
  inside && $0 == "<!-- env " env ": end -->" { open = 0 }
  END { exit bad }
' README.md; then
  echo "resources: README.md's \`<!-- env $resources_env: begin -->\` has no \`<!-- env $resources_env: end -->\` before" \
    "the next environment's or the section's end; put it back, so the lines after it are kept, and run this again" >&2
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
