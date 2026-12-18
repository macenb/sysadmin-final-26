# CIS Docker Benchmark — Compliance Matrix

Target: **CIS Docker Benchmark v1.6.0** against `docker-host` (Ubuntu 22.04,
Docker Engine). Assessed with
[`docker-bench-security`](https://github.com/docker/docker-bench-security); run
via `scripts/run-docker-bench.sh`. Status reflects the configuration applied by
`iac/ansible` and `stack/docker-compose.yml`.

Legend: ✅ implemented · ⚠️ partial · ❌ exception (justified).

## Section 1 — Host configuration

| Control | Implementation | Status |
| --- | --- | --- |
| 1.1.x Create a separate partition / keep host updated | `/var/lib/docker` on its own LVM volume; unattended-upgrades on | ✅ (ansible `common`) |
| 1.2.1 Harden the host (CIS Linux) | `common` role: SSH hardening, auditd, firewall, no root login | ✅ |
| 1.2.3 auditd on Docker files | audit rules on `/usr/bin/dockerd`, `/etc/docker`, `/var/lib/docker` | ✅ |

## Section 2 — Docker daemon configuration (`/etc/docker/daemon.json`)

| Control | Implementation | Status |
| --- | --- | --- |
| 2.1 Default bridge not used for app | all app traffic on user-defined `frontend`/`backend` nets | ✅ |
| 2.2 Log level `info` | `"log-level":"info"` | ✅ |
| 2.5 `live-restore` | `"live-restore":true` | ✅ |
| 2.6 Disable userland proxy | `"userland-proxy":false` | ✅ |
| 2.8 Enable user namespace remap | `"userns-remap":"default"` | ✅ |
| 2.11 `no-new-privileges` default | `"no-new-privileges":true` | ✅ |
| 2.13 Disable legacy registry (v1) | default on modern Docker | ✅ |
| 2.14 icc disabled on default bridge | `"icc":false` | ✅ |
| 2.15 Log driver + rotation | `json-file` with `max-size`/`max-file`; forwarded to Wazuh | ✅ |
| 2.17 TLS auth for daemon socket | daemon socket is **local only**, not exposed over TCP → control N/A | ❌ N/A: no remote daemon socket; managed via SSH |

## Section 3 — Docker daemon files/directories

| Control | Implementation | Status |
| --- | --- | --- |
| 3.1–3.22 Ownership/perms of `docker.service`, `daemon.json`, `/etc/docker`, certs | set by `common`/`docker_host` roles (`root:root`, `0644`/`0600`) | ✅ |

## Section 4 — Container images and build

| Control | Implementation | Status |
| --- | --- | --- |
| 4.1 A user for the container (non-root) | `USER app` in `web` Dockerfile; Postgres runs as `postgres` | ✅ |
| 4.2 Trusted base images | pinned digests, official `python:3.12-slim`, `postgres:16`, `caddy:2` | ✅ |
| 4.3 No unnecessary packages | multi-stage build; slim base; no build tools in final | ✅ |
| 4.4 Scan and rebuild images | Trivy gate on HIGH/CRITICAL in `pipeline/build-scan-sign.sh` | ✅ |
| 4.5 Content trust / signing | `cosign` sign + `deploy-gate.sh` verify (Docker Content Trust not used — cosign chosen) | ✅ |
| 4.6 HEALTHCHECK | `HEALTHCHECK` in web Dockerfile; compose `healthcheck` for db | ✅ |
| 4.7 Do not use `latest` | all images pinned by tag + digest | ✅ |
| 4.9 Use COPY not ADD | Dockerfiles use `COPY` | ✅ |
| 4.10 No secrets in images | Docker secrets at runtime; none in layers | ✅ |

## Section 5 — Container runtime (enforced in `docker-compose.yml`)

| Control | Implementation | Status |
| --- | --- | --- |
| 5.1 AppArmor profile | `docker-default` not disabled; no `security_opt: apparmor=unconfined` | ✅ |
| 5.3 Linux capabilities restricted | `cap_drop: [ALL]`; only `web`/`caddy` add back minimal (`NET_BIND_SERVICE` on caddy) | ✅ |
| 5.4 No privileged containers | no `privileged: true` anywhere | ✅ |
| 5.5 Sensitive host dirs not mounted | only named volumes; no `/`, `/etc`, `/proc` binds | ✅ |
| 5.7 Privileged ports not mapped | Caddy publishes 443 (allowed, service port); nothing <1024 elsewhere | ✅ |
| 5.9 Host network namespace not shared | no `network_mode: host` | ✅ |
| 5.10 Memory limits | `mem_limit` per service | ✅ |
| 5.11 CPU priority set | `cpus` per service | ✅ |
| 5.12 Read-only root filesystem | `read_only: true` on `web`, `caddy`; `db` uses named volume + `read_only` where possible | ✅ / ⚠️ db |
| 5.13 Bind to specific host interface | `443` published on the `docker-host` IP (`172.19.5.10`) only | ✅ |
| 5.14 Restart policy `on-failure:5` | set per service | ✅ |
| 5.15 Host PID namespace not shared | no `pid: host` | ✅ |
| 5.16 Host IPC namespace not shared | no `ipc: host` | ✅ |
| 5.19 Mount propagation not shared | default | ✅ |
| 5.21 seccomp not disabled | default seccomp profile kept | ✅ |
| 5.25 `no-new-privileges` | `security_opt: ["no-new-privileges:true"]` per service | ✅ |
| 5.28 PIDs cgroup limit | `pids_limit` per service | ✅ |
| 5.31 Docker socket not mounted | not mounted in any container | ✅ |

## Section 6 — Docker security operations

| Control | Implementation | Status |
| --- | --- | --- |
| 6.1 Avoid image sprawl | registry retention + prune cron; only signed tags kept | ✅ |
| 6.2 Avoid container sprawl | compose-managed lifecycle; `docker system prune` cron | ✅ |

## Justified exceptions

- **2.17 / daemon TCP TLS** — the Docker socket is never exposed over TCP; all
  admin is via SSH. The control does not apply, so no daemon client certs exist.
- **5.12 on `db`** — Postgres needs a writable data dir. The container root
  filesystem is read-only **except** the named data volume and required
  `tmpfs`; full read-only root is not possible for a stateful DB. Compensating:
  the volume is not a host-sensitive path and `db` has no network egress.

## Evidence capture

Run before hardening (fresh host) and after (`site.yml` applied):

```bash
scripts/run-docker-bench.sh | tee evidence/docker-bench-after.txt
```

Keep `evidence/docker-bench-before.txt` and `-after.txt`, plus Trivy JSON for
each image before/after remediation, for the "Scan evidence" rubric item.
