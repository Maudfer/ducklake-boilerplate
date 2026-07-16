"""Shared DuckDB configuration for attaching the DuckLake catalog.

Reads connection details from the environment (see docker-compose.yml)
and produces the SQL needed to talk to MinIO and attach the lake.
"""

import os


def sql_quote(value: str) -> str:
    return "'" + value.replace("'", "''") + "'"


def connection_sql() -> list[str]:
    postgres_host = os.getenv("POSTGRES_HOST", "postgres")
    postgres_port = os.getenv("POSTGRES_PORT", "5432")
    postgres_user = os.getenv("POSTGRES_USER", "postgres")
    postgres_password = os.getenv("POSTGRES_PASSWORD", "postgres")
    ducklake_db = os.getenv("DUCKLAKE_POSTGRES_DB", "ducklake_catalog")
    ducklake_bucket = os.getenv("MINIO_DUCKLAKE_BUCKET", "ducklake")
    minio_region = os.getenv("MINIO_REGION", "us-east-1")
    minio_root_user = os.getenv("MINIO_ROOT_USER", "minioadmin")
    minio_root_password = os.getenv("MINIO_ROOT_PASSWORD", "minioadmin")
    minio_endpoint = os.getenv("MINIO_ENDPOINT", "minio:9000")

    ducklake_data_path = f"s3://{ducklake_bucket}/"

    ducklake_path = (
        f"ducklake:postgres:dbname={ducklake_db} "
        f"host={postgres_host} port={postgres_port} "
        f"user={postgres_user} password={postgres_password}"
    )

    return [
        "LOAD httpfs;",
        "LOAD postgres;",
        "LOAD ducklake;",
        f"SET s3_region = {sql_quote(minio_region)};",
        "SET s3_url_style = 'path';",
        "SET s3_use_ssl = false;",
        f"SET s3_endpoint = {sql_quote(minio_endpoint)};",
        f"SET s3_access_key_id = {sql_quote(minio_root_user)};",
        f"SET s3_secret_access_key = {sql_quote(minio_root_password)};",
        (
            "CREATE OR REPLACE PERSISTENT SECRET minio_local "
            f"(TYPE S3, KEY_ID {sql_quote(minio_root_user)}, "
            f"SECRET {sql_quote(minio_root_password)}, "
            f"REGION {sql_quote(minio_region)}, "
            f"ENDPOINT {sql_quote(minio_endpoint)}, "
            "URL_STYLE 'path', USE_SSL false);"
        ),
        # METADATA_CATALOG renames the implicit Postgres attach (default
        # "__ducklake_metadata_lakehouse"), which would otherwise sort first
        # and become the default database for new DuckDB UI notebook cells.
        (
            f"ATTACH {sql_quote(ducklake_path)} AS lakehouse "
            f"(DATA_PATH {sql_quote(ducklake_data_path)}, "
            "METADATA_CATALOG 'lakehouse_meta');"
        ),
        "USE lakehouse;",
    ]
