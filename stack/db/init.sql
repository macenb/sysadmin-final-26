-- Minimal schema for the demo app. Runs once on first DB init.
CREATE TABLE IF NOT EXISTS visits (
    id      SERIAL PRIMARY KEY,
    seen_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    note    TEXT
);

-- Least-privilege: app role can read/write data, not alter schema.
-- (appuser is the owner here for simplicity; tighten with a separate role in prod.)
