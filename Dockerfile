FROM python:3.12-slim

WORKDIR /usr/app

RUN apt-get update \
    && apt-get install -y --no-install-recommends git libpq-dev gcc \
    && rm -rf /var/lib/apt/lists/*

RUN pip install --no-cache-dir \
    "dbt-core~=1.11.0" \
    "dbt-postgres~=1.11.0"