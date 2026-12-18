#!/usr/bin/env bash
# deploy-gate.sh  — runs on docker-host. The runtime trust boundary.
# For EVERY image the stack would run, it:
#   1. re-scans with Trivy (defense in depth; registry content can change), and
#   2. verifies the cosign signature against the project PUBLIC key.
# Only if all images pass does it `docker compose up -d`. Plain Docker does NOT
# verify signatures on its own — this script is that enforcement (CIS 4.5 / T2/T10).
set -euo pipefail

STACK_DIR="${STACK_DIR:-../stack}"
COSIGN_PUB="${COSIGN_PUB:-./cosign/cosign.pub}"
POLICY="$(dirname "$0")/trivy.yaml"

# Images to enforce. Override via env to pin exact signed digests.
WEB_IMAGE="${WEB_IMAGE:-registry.lab.local:5000/web:v1.0.0}"
DB_IMAGE="${DB_IMAGE:-registry.lab.local:5000/postgres:16.4}"
PROXY_IMAGE="${PROXY_IMAGE:-registry.lab.local:5000/caddy:2.8}"

verify_image() {
  local img="$1"
  echo "==> Verifying ${img}"
  echo "    - cosign signature"
  local cerr
  if ! cerr="$(cosign verify --key "$COSIGN_PUB" --insecure-ignore-tlog "$img" 2>&1 >/dev/null)"; then
    echo "!! REFUSED: ${img} is not signed by the project key." >&2
    # Surface the real cause: wrong key ("do not match threshold"),
    # no signature ("no signatures found"), or registry/TLS error.
    printf '   cosign: %s\n' "$(printf '%s\n' "$cerr" | grep -iE 'match|signatures|error|x509|denied' | head -1)" >&2
    return 1
  fi
  echo "    - Trivy re-scan"
  if ! trivy image --config "$POLICY" "$img" >/dev/null; then
    echo "!! REFUSED: ${img} has HIGH/CRITICAL findings." >&2
    return 1
  fi
  echo "    OK"
}

for img in "$WEB_IMAGE" "$DB_IMAGE" "$PROXY_IMAGE"; do
  verify_image "$img"
done

echo "==> All images scanned + signed. Deploying."
WEB_IMAGE="$WEB_IMAGE" DB_IMAGE="$DB_IMAGE" PROXY_IMAGE="$PROXY_IMAGE" \
  docker compose -f "${STACK_DIR}/docker-compose.yml" up -d

echo "OK: stack deployed."
