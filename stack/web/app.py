import os
import pathlib
import psycopg2
from flask import Flask, jsonify

app = Flask(__name__)


def _db_password() -> str:
    # Secret delivered at runtime via Docker secret, never via image/env literal.
    path = os.environ.get("DB_PASSWORD_FILE", "/run/secrets/db_password")
    return pathlib.Path(path).read_text().strip()


def _conn():
    return psycopg2.connect(
        host=os.environ.get("DB_HOST", "db"),
        dbname=os.environ.get("DB_NAME", "appdb"),
        user=os.environ.get("DB_USER", "appuser"),
        password=_db_password(),
        connect_timeout=5,
    )


@app.get("/healthz")
def healthz():
    return jsonify(status="ok"), 200


@app.get("/")
def index():
    with _conn() as c, c.cursor() as cur:
        cur.execute("INSERT INTO visits (note) VALUES (%s) RETURNING id;", ("hit",))
        new_id = cur.fetchone()[0]
        cur.execute("SELECT count(*) FROM visits;")
        total = cur.fetchone()[0]
    return jsonify(message="C5 secure container platform", visit_id=new_id, total_visits=total)


if __name__ == "__main__":
    # Dev only; production serves via gunicorn (see Dockerfile CMD).
    app.run(host="0.0.0.0", port=8000)
