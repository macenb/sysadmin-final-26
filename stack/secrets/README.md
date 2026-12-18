# Secrets (gitignored — never commit)

Populate this directory on `docker-host` before deploy. Nothing here is in git
(see repo `.gitignore`). This satisfies CIS 4.10 / threat T6: secrets are
delivered at runtime via Docker secrets and mounted TLS material, never baked
into images or committed env files.

See [`secrets.example.env`](secrets.example.env) for the **full project secrets
checklist** (Proxmox token, cosign, registry creds, etc.) and where each value
goes. The files below are the ones that live in *this* directory.

Required files:

| File | Source | Perms |
| --- | --- | --- |
| `db_password` | generated secret, single line, no trailing newline | `0600 root:root` |
| `proxy.crt` | server cert for `proxy.lab.local`, issued by win-ca | `0644` |
| `proxy.key` | matching private key | `0600` |

Generate the DB password:

```bash
umask 077
openssl rand -base64 32 | tr -d '\n' > db_password
```

The same value seeds Postgres (`POSTGRES_PASSWORD_FILE`) and is read by the web
app (`DB_PASSWORD_FILE`) — both via `/run/secrets/db_password`, so the plaintext
never appears in `docker inspect` env or image layers.
