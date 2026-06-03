# Container image for running the CXAS CI test lifecycle in a hermetic env.
# Mirrors the official cxas-scrapi scaffolding. Entry point is the `cxas` CLI.
FROM python:3.12-slim

# uv for fast installs
COPY --from=ghcr.io/astral-sh/uv:latest /uv /uvbin --link
ENV PATH="/uvbin:${PATH}"

WORKDIR /app

RUN apt-get update && apt-get install -y --no-install-recommends git wget \
    && rm -rf /var/lib/apt/lists/*

# Pre-GA CES v1beta client (cached layer).
RUN URL="https://storage.googleapis.com/gassets-api-ai/" && \
    URL="${URL}ces-client-libraries/v1beta/ces-v1beta-py.tar" && \
    wget -q "$URL" && \
    uv pip install --system ces-v1beta-py.tar --quiet && \
    rm ces-v1beta-py.tar

COPY requirements.txt .
RUN uv pip install --system --no-cache-dir -r requirements.txt

COPY . .

ENTRYPOINT ["cxas"]
