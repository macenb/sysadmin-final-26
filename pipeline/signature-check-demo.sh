#!/usr/bin/env bash
# Demo 2: signature check (runs on docker-host, the deploy gate host).
# Shows the gate REFUSE an unsigned image, then ACCEPT a signed one.
#   - unsigned image -> cosign verify fails  -> deploy blocked
#   - signed image   -> cosign verify passes -> safe to deploy (deploy-gate.sh / compose up)
#
# Prereqs: cosign.pub present (shipped by the pipeline role), the signed image
# produced by build-scan-sign.sh, and `docker login registry.lab.local:5000`.
set -uo pipefail
cd "$(dirname "$0")"

REGISTRY="${REGISTRY:-registry.lab.local:5000}"
COSIGN_PUB="${COSIGN_PUB:-./cosign/cosign.pub}"
SIGNED="${SIGNED:-${REGISTRY}/web:v1.0.0}"        # signed by build-scan-sign.sh
UNSIGNED="${UNSIGNED:-${REGISTRY}/web:unsigned}"  # pushed below WITHOUT a signature

[[ -f "$COSIGN_PUB" ]] || { echo "!! missing $COSIGN_PUB (cosign public key)" >&2; exit 2; }

verify() { cosign verify --key "$COSIGN_PUB" --insecure-ignore-tlog "$1" >/dev/null 2>&1; }

echo "==> Setup: create an UNSIGNED image at ${UNSIGNED}"
# Distinct image (different digest than the signed one) with NO signature attached.
docker pull busybox:1.36 >/dev/null 2>&1 || true
docker tag busybox:1.36 "$UNSIGNED"
if ! docker push "$UNSIGNED" >/dev/null 2>&1; then
  echo "!! could not push ${UNSIGNED} — run 'docker login ${REGISTRY}' first." >&2; exit 2
fi

echo
echo "==> 1/2  Deploy attempt with UNSIGNED image (expect REFUSED)"
if verify "$UNSIGNED"; then
  echo "!! UNEXPECTED: unsigned image passed verification" >&2; exit 1
fi
echo "    REFUSED: ${UNSIGNED} has no valid signature by the project key — deploy blocked. OK"

echo
echo "==> 2/2  Deploy attempt with SIGNED image (expect ACCEPTED)"
if ! verify "$SIGNED"; then
  echo "!! ${SIGNED} failed verification — run ./build-scan-sign.sh web first, and check COSIGN_PUB." >&2
  exit 1
fi
echo "    ACCEPTED: signature valid — safe to deploy."
echo "    real deploy: WEB_IMAGE=${SIGNED} ./deploy-gate.sh   (verifies every image, then compose up)"

echo
echo "Demo 2 complete: unsigned refused, signed accepted."
