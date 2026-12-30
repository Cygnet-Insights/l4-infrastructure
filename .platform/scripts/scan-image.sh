#!/usr/bin/env bash
# generated — edit in custom/, not here
# Scans an image at its digest with the scanner delivery/scanning.yaml names, refusing it at the gate it names, as an
# app's build is refused, then writes its SBOM where the job asks, for the signing step to attest: a base image the
# presets build on is held to the same gate as the apps built on it, and nothing that failed the gate is signed.
# Usage: scan-image.sh IMAGE@DIGEST SBOM
set -euo pipefail

reference="${1:?usage: scan-image.sh IMAGE@DIGEST SBOM}"
sbom="${2:?usage: scan-image.sh IMAGE@DIGEST SBOM}"
scanner="$(yq -r '.scanner' delivery/scanning.yaml)"
gate="$(yq -r '.gate' delivery/scanning.yaml)"
severities="$(yq -r '.severities' delivery/scanning.yaml)"
case "$scanner" in
  trivy) trivy image --exit-code 1 --severity "$severities" --no-progress "$reference" ;;
  grype) grype "$reference" --fail-on "$gate" --quiet ;;
  *)
    echo "delivery/scanning.yaml names $scanner, a scanner this script does not run" >&2
    exit 1
    ;;
esac
syft "$reference" --output "spdx-json=$sbom"
