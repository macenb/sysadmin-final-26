#!/usr/bin/env bash
# mirror-sign.sh <upstream-ref> <registry-ref>
# Mirror a trusted UPSTREAM image (e.g. Docker Hub) into the private registry,
# scan it, push it, and sign it with the PROJECT key — so deploy-gate.sh accepts
# it exactly like a locally built image. Use for prebuilt third-party images
# that have no Dockerfile (postgres, caddy, ...).
#
# Runs on the registry VM (/opt/platform/pipeline). Needs Docker + Trivy + cosign
# + the Lab Root CA trusted, `docker login registry.lab.local:5000`, and
# COSIGN_PASSWORD in the environment (set -a; . cosign/.env; set +a).
#
# Examples:
#   ./mirror-sign.sh postgres:16.4-alpine registry.lab.local:5000/postgres:16.4
#   ./mirror-sign.sh caddy:2.8-alpine     registry.lab.local:5000/caddy:2.8
set -euo pipefail
cd "$(dirname "$0")"          # resolve ./cosign, ./trivy.yaml from here

SRC="${1:?usage: mirror-sign.sh <upstream-ref> <registry-ref>}"
DST="${2:?usage: mirror-sign.sh <upstream-ref> <registry-ref>}"
COSIGN_KEY="${COSIGN_KEY:-./cosign/cosign.key}"
COSIGN_PUB="${COSIGN_PUB:-./cosign/cosign.pub}"
SIGNING_CONFIG="${SIGNING_CONFIG:-./cosign/offline-signing-config.json}"
POLICY="./trivy.yaml"
EVID="$(printf '%s' "${DST##*/}" | tr '/:' '__')"

echo "==> [1/4] Pull trusted upstream ${SRC} and re-tag -> ${DST}"
docker pull "$SRC"
docker tag "$SRC" "$DST"

echo "==> [2/4] Trivy scan gate (aborts on HIGH/CRITICAL)"
mkdir -p evidence
trivy image --config "$POLICY" --format json -o "evidence/${EVID}.json" "$DST" || true
if ! trivy image --config "$POLICY" "$DST"; then
  echo "!! BLOCKED: ${DST} has fixable HIGH/CRITICAL findings. Not pushing, not signing." >&2
  echo "   Pick a patched upstream tag (newer base) and retry." >&2
  exit 1
fi

echo "==> [3/4] Push ${DST}"
# Authoritative tag->digest from the push output (see build-scan-sign.sh).
PUSH_OUT="$(docker push "$DST" 2>&1)"; printf '%s\n' "$PUSH_OUT"
PDIG="$(printf '%s\n' "$PUSH_OUT" | sed -n 's/.*digest: \(sha256:[0-9a-f]\{64\}\).*/\1/p' | head -1)"
[[ -n "$PDIG" ]] || { echo "!! could not parse pushed digest from docker push output" >&2; exit 1; }
DIGEST="${DST%:*}@${PDIG}"

echo "==> [4/4] cosign sign (key-based, by digest, offline)"
: "${COSIGN_PASSWORD:?set COSIGN_PASSWORD — run: set -a; . cosign/.env; set +a}"
if [[ ! -f "$SIGNING_CONFIG" ]]; then
  echo "    creating offline signing-config: $SIGNING_CONFIG"
  cosign signing-config create \
    --no-default-rekor --no-default-tsa --no-default-fulcio --no-default-oidc \
    --out "$SIGNING_CONFIG"
fi
cosign sign --key "$COSIGN_KEY" --signing-config "$SIGNING_CONFIG" --yes "$DIGEST"

echo "    self-verify with ${COSIGN_PUB}"
if ! cosign verify --key "$COSIGN_PUB" --insecure-ignore-tlog "$DIGEST" >/dev/null 2>&1; then
  echo "!! SIGNED, BUT ${COSIGN_PUB} does NOT verify it — cosign.key and cosign.pub are not a pair." >&2
  exit 1
fi

echo "OK: mirrored + signed ${DIGEST}"
echo "    deploy pins: DB_IMAGE / PROXY_IMAGE = ${DIGEST}"
