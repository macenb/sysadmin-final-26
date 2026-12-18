#!/usr/bin/env bash
# CIS Docker Benchmark evidence. Run on docker-host before and after hardening.
#   ./run-docker-bench.sh | tee ../evidence/docker-bench-after.txt
set -euo pipefail
BENCH_DIR="${BENCH_DIR:-/opt/docker-bench-security}"

if [[ ! -d "$BENCH_DIR" ]]; then
  git clone https://github.com/docker/docker-bench-security.git "$BENCH_DIR"
fi
cd "$BENCH_DIR"
sudo ./docker-bench-security.sh -l /tmp/docker-bench.log
echo "Full log: /tmp/docker-bench.log"
