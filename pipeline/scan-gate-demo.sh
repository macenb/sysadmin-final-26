#!/usr/bin/env bash
# scan-gate-demo.sh [service]
# Proves the Trivy scan gate BLOCKS a deliberately vulnerable image.
# Builds <service>/Dockerfile.vuln, scans it, and asserts the gate REJECTS it.
# Nothing is pushed or signed.
#
# Exit codes:
#   0  gate correctly BLOCKED the vulnerable image (the demo succeeded)
#   1  gate PASSED a vulnerable image (policy too loose — a real problem)
#   2  no Dockerfile.vuln for the service
set -euo pipefail
cd "$(dirname "$0")"

SERVICE="${1:-web}"
REGISTRY="${REGISTRY:-registry.lab.local:5000}"
IMAGE="${REGISTRY}/${SERVICE}:vuln"
CTX="../stack/${SERVICE}"
DOCKERFILE="${CTX}/Dockerfile.vuln"
POLICY="./trivy.yaml"

if [[ ! -f "$DOCKERFILE" ]]; then
  echo "!! ${DOCKERFILE} not found — this demo needs a deliberately vulnerable Dockerfile." >&2
  exit 2
fi

echo "==> [1/2] Build vulnerable ${IMAGE} from ${DOCKERFILE}"
docker build -f "$DOCKERFILE" -t "$IMAGE" "$CTX"

echo "==> [2/2] Trivy scan gate (expected to BLOCK)"
mkdir -p evidence
# Non-gating evidence report (|| true so a non-zero here never aborts the demo).
trivy image --config "$POLICY" --format json -o "evidence/${SERVICE}-vuln.json" "$IMAGE" || true

# The gating scan is EXPECTED to fail. Running it as an `if` condition is exempt
# from `set -e`, so the non-zero exit does not kill this script.
if trivy image --config "$POLICY" "$IMAGE"; then
  echo "!! DEMO FAILED: the gate PASSED a vulnerable image — tighten trivy.yaml." >&2
  exit 1
fi

echo
echo "OK: gate correctly BLOCKED ${IMAGE} (HIGH/CRITICAL found). Not pushed, not signed."
echo "    evidence: evidence/${SERVICE}-vuln.json"
