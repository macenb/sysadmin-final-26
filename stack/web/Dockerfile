# Multi-stage, non-root, slim — CIS Docker 4.1/4.3/4.6/4.9.
FROM python:3.12-slim AS build
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir --prefix=/install -r requirements.txt

FROM python:3.12-slim
# Patch base-OS packages that have fixes available, so the Trivy gate sees zero
# fixable HIGH/CRITICAL. Then create the non-root user (CIS 4.1); uid matches
# compose `user:` 10001.
RUN apt-get update \
    && apt-get upgrade -y \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd -g 10001 app \
    && useradd -u 10001 -g app -M -s /usr/sbin/nologin app
COPY --from=build /install /usr/local
WORKDIR /app
COPY app.py .
USER 10001:10001
EXPOSE 8000
HEALTHCHECK --interval=30s --timeout=5s --retries=3 \
  CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/healthz')" || exit 1
# gunicorn, 2 workers, bound to all interfaces inside the container network only.
# --access-logfile/--error-logfile to stdout so every request is captured by the
# docker json-file log driver and forwarded to Wazuh by the host agent.
CMD ["gunicorn", "-b", "0.0.0.0:8000", "-w", "2", \
     "--access-logfile", "-", "--error-logfile", "-", "app:app"]
