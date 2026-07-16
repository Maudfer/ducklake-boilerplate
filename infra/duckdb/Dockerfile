FROM python:3.12-slim

ENV PYTHONUNBUFFERED=1

RUN apt-get update \
    && apt-get install -y --no-install-recommends curl nginx unzip \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL https://github.com/duckdb/duckdb/releases/download/v1.5.2/duckdb_cli-linux-amd64.zip -o /tmp/duckdb.zip \
    && unzip /tmp/duckdb.zip -d /usr/local/bin \
    && chmod +x /usr/local/bin/duckdb \
    && rm /tmp/duckdb.zip

RUN duckdb -c "INSTALL httpfs; INSTALL postgres; INSTALL ducklake; INSTALL ui;"

WORKDIR /app

COPY entrypoint.sh /app/entrypoint.sh
COPY lake_config.py /app/lake_config.py
COPY start_ui.py /app/start_ui.py
COPY seed.py /app/seed.py
COPY seed.sql /app/seed.sql

RUN chmod +x /app/entrypoint.sh

EXPOSE 4213

ENTRYPOINT ["/app/entrypoint.sh"]
