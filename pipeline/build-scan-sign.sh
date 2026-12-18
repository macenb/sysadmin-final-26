#!/usr/bin/env bash
# build-scan-sign.sh <service> [tag]
# Runs on the registry VM (/opt/platform/pipeline), provisioned by the Ansible
# pipeline role. Needs Docker + Trivy + cosign + the Lab Root CA trusted, plus
# `docker login registry.lab.local:5000` and COSIGN_PASSWORD in the environment.
#
# HAPPY PATH ONLY:  build -> Trivy gate (must PASS) -> push -> cosign sign.
# Nothing reaches the registry unless the scan passes; nothing is signed unless
# pushed. To demonstrate the gate BLOCKING a bad image, use ./scan-gate-demo.sh.
set -euo pipefail
cd "$(dirname "$0")"          # resolve ../stack, ./cosign, ./trivy.yaml from here

SERVICE="${1:?usage: build-scan-sign.sh <service> [tag]}"
TAG="${2:-v1.0.0}"
REGISTRY="${REGISTRY:-registry.lab.local:5000}"
IMAGE="${REGISTRY}/${SERVICE}:${TAG}"
CTX="../stack/${SERVICE}"
DOCKERFILE="${CTX}/Dockerfile"
COSIGN_KEY="${COSIGN_KEY:-./cosign/cosign.key}"
SIGNING_CONFIG="${SIGNING_CONFIG:-./cosign/offline-signing-config.json}"
POLICY="./trivy.yaml"

echo "==> [1/4] Build ${IMAGE} from ${DOCKERFILE}"
docker build -f "$DOCKERFILE" -t "$IMAGE" "$CTX"

echo "==> [2/4] Trivy scan gate (aborts on HIGH/CRITICAL)"
mkdir -p evidence
# Keep a full JSON report as evidence (non-gating), then run the gating scan.
trivy image --config "$POLICY" --format json -o "evidence/${SERVICE}-${TAG}.json" "$IMAGE" || true
if ! trivy image --config "$POLICY" "$IMAGE"; then
  echo "!! BLOCKED: ${IMAGE} has HIGH/CRITICAL findings. Not pushing, not signing." >&2
  echo "   Fix the image (or demo the block with ./scan-gate-demo.sh ${SERVICE})." >&2
  exit 1
fi

echo "==> [3/4] Push ${IMAGE}"
# Capture the digest the registry assigns to THIS tag (authoritative). Parsing
# the push output avoids RepoDigests[0], which can point at a stale/other-repo
# digest when the image has several repo digests — the classic cause of
# "signed OK but deploy-gate says not signed".
PUSH_OUT="$(docker push "$IMAGE" 2>&1)"; printf '%s\n' "$PUSH_OUT"
PDIG="$(printf '%s\n' "$PUSH_OUT" | sed -n 's/.*digest: \(sha256:[0-9a-f]\{64\}\).*/\1/p' | head -1)"
[[ -n "$PDIG" ]] || { echo "!! could not parse pushed digest from docker push output" >&2; exit 1; }
DIGEST="${IMAGE%:*}@${PDIG}"   # repo@sha256:... that the tag resolves to

echo "==> [4/4] cosign sign (key-based, by digest, offline)"
# COSIGN_PASSWORD must match the key's passphrase (source cosign/.env).
: "${COSIGN_PASSWORD:?set COSIGN_PASSWORD — run: set -a; . cosign/.env; set +a}"
# cosign v3.1.6 defaults to a signing-config that requires a transparency log,
# which rejects --tlog-upload=false. Use an offline signing-config with no Rekor/
# TSA/Fulcio/OIDC (created once, offline). deploy-gate.sh verifies with
# --insecure-ignore-tlog to match.
if [[ ! -f "$SIGNING_CONFIG" ]]; then
  echo "    creating offline signing-config: $SIGNING_CONFIG"
  cosign signing-config create \
    --no-default-rekor --no-default-tsa --no-default-fulcio --no-default-oidc \
    --out "$SIGNING_CONFIG"
fi
cosign sign --key "$COSIGN_KEY" --signing-config "$SIGNING_CONFIG" --yes "$DIGEST"

# Self-verify immediately with the PUBLIC key deploy-gate will use. Catches a
# key/pub mismatch here (loud failure) instead of silently later at deploy time.
COSIGN_PUB="${COSIGN_PUB:-./cosign/cosign.pub}"
echo "    self-verify with ${COSIGN_PUB}"
if ! cosign verify --key "$COSIGN_PUB" --insecure-ignore-tlog "$DIGEST" >/dev/null 2>&1; then
  echo "!! SIGNED, BUT ${COSIGN_PUB} does NOT verify it — cosign.key and cosign.pub are not a pair." >&2
  echo "   Fix: regenerate a matched pair, then re-run:" >&2
  echo "     cd cosign && rm -f cosign.key cosign.pub && cosign generate-key-pair && cd .." >&2
  echo "   (update cosign/.env with the new COSIGN_PASSWORD, and redistribute cosign.pub to docker-host)" >&2
  exit 1
fi

echo "OK: signed ${DIGEST}"
echo "    deploy with: WEB_IMAGE=${DIGEST} ./deploy-gate.sh   (digest pins the signed artifact)"
