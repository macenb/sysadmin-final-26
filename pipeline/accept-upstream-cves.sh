#!/usr/bin/env bash
# accept-upstream-cves.sh <image> "<reason>"
# Append the fixable HIGH/CRITICAL CVE IDs of an UPSTREAM image to .trivyignore,
# under a dated, justified block — a documented risk-acceptance for base-image
# CVEs that have no rebuilt published tag yet. Both build-scan-sign.sh and
# deploy-gate.sh auto-load .trivyignore from this directory, so the gate then
# accepts the image while still blocking any NEW/unknown CVEs.
#
# Example:
#   ./accept-upstream-cves.sh postgres:16.4-alpine "official image, no patched tag"
set -euo pipefail
cd "$(dirname "$0")"

IMG="${1:?usage: accept-upstream-cves.sh <image> \"<reason>\"}"
REASON="${2:?usage: accept-upstream-cves.sh <image> \"<reason>\"}"
POLICY="./trivy.yaml"
IGN="./.trivyignore"
REVIEW="$(date -d '+90 days' +%F 2>/dev/null || date +%F)"

# Pull VulnerabilityID from JSON so every ID format is caught (CVE-, GHSA-, ...),
# not just CVE-, and only the fixable HIGH/CRITICAL the policy gates on.
ids="$(trivy image --config "$POLICY" -f json "$IMG" 2>/dev/null \
        | jq -r '.Results[]?.Vulnerabilities[]?.VulnerabilityID' | sort -u)"
[[ -n "$ids" ]] || { echo "No fixable HIGH/CRITICAL IDs found for ${IMG}; nothing to accept."; exit 0; }

{
  echo ""
  echo "# --- ${IMG}: ${REASON}. Accepted $(date +%F), review ${REVIEW}. ---"
  printf '%s\n' "$ids"
} >> "$IGN"

echo "Appended $(printf '%s\n' "$ids" | wc -l | tr -d ' ') accepted CVE IDs for ${IMG} to ${IGN}."
echo "Review/trim this list once a patched upstream image is available."
