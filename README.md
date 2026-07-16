# DuckLake Boilerplate

A minimal, batteries-included [DuckLake](https://ducklake.select/) lakehouse you can spin up with a single `docker compose up`. Postgres holds the catalog metadata, MinIO holds the data as Parquet files, and DuckDB is the query engine — with the official DuckDB UI served in your browser.

It comes pre-seeded with a tiny coffee-shop dataset written across several snapshots, so time travel, change feeds, and the rest of DuckLake's tricks work out of the box instead of greeting you with an empty catalog.

```
┌─────────────────┐      catalog (tables, snapshots,      ┌──────────────┐
│    Postgres     │◄──── schema versions, file lists) ────│    DuckDB    │
│ ducklake_catalog│                                       │  (UI + CLI)  │
└─────────────────┘                                       └──────┬───────┘
                                                                 │
┌─────────────────┐      data (plain Parquet files            reads &
│      MinIO      │◄──── on S3-compatible storage) ────────── writes
│  s3://ducklake  │
└─────────────────┘
```

## Quickstart

```sh
docker compose up -d --build
```

That's it. The first run builds the DuckDB image, creates the catalog database and bucket, and runs a one-shot `seed` job that loads the demo data. When it settles:

| Service       | URL                                            | Credentials             |
| ------------- | ---------------------------------------------- | ----------------------- |
| DuckDB UI     | http://localhost:4213                          | —                       |
| MinIO console | http://localhost:9001                          | `minioadmin` / `minioadmin` |
| Postgres      | `localhost:5432`, db `ducklake_catalog`        | `postgres` / `postgres` |

Open the **DuckDB UI**, and the lake is already attached as `lakehouse` and set as the default database. Try:

```sql
SELECT
    p.name,
    sum(o.quantity * p.price) AS revenue
FROM cafe.orders o
JOIN cafe.products p USING (product_id)
GROUP BY ALL
ORDER BY revenue DESC;
```

## The demo data (and why it's seeded in steps)

The `seed` container loads a small coffee shop — `cafe.products` (8 items) and `cafe.orders` (500 orders over the last 30 days) — deliberately spread across **separate transactions**, because every committed transaction in DuckLake is a snapshot. On a fresh stack you get snapshots 0–7: schema and tables created, the product catalog loaded, 500 orders loaded (~6% cancelled), the espresso price raised from 2.50 to 2.90, and finally all cancelled orders deleted.

So the lake ships with real history. The cancelled orders are gone from the current version, but time travel finds them:

```sql
-- list all snapshots and what changed in each
SELECT * FROM ducklake_snapshots('lakehouse');

-- resurrect the deleted cancelled orders (inserted in snapshot 5)
SELECT count(*)
FROM cafe.orders AT (VERSION => 5)
WHERE status = 'cancelled';

-- diff two snapshots
SELECT * FROM ducklake_table_changes('lakehouse', 'cafe', 'orders', 0, 10);
```

More in [examples/queries.sql](examples/queries.sql).

## Poking behind the curtain

The whole point of DuckLake is that there's no magic file format — it's Parquet files plus a SQL catalog:

- **MinIO console** (http://localhost:9001) → browse the `ducklake` bucket and see the actual Parquet files under `cafe/orders/` — including a separate `-delete.parquet` file recording the deleted cancelled orders. (You won't see files for `cafe.products`: DuckLake inlines small writes into the catalog instead of creating tiny parquet files. `CALL ducklake_flush_inlined_data('lakehouse')` writes them out.)
- **Postgres** → the catalog is just tables:

  ```sh
  docker compose exec postgres psql -U postgres -d ducklake_catalog \
    -c "SELECT table_name FROM information_schema.tables WHERE table_schema = 'public';"
  ```

  You'll find `ducklake_snapshot`, `ducklake_table`, `ducklake_data_file`, and friends — the entire lakehouse state, queryable with plain SQL.

## Connecting from your own DuckDB

The stack publishes Postgres on `5432` and MinIO on `9000`, so any DuckDB (CLI, Python, anything) on your machine can attach to the same lake:

```sql
INSTALL ducklake; INSTALL postgres; INSTALL httpfs;

CREATE OR REPLACE SECRET minio_local (
    TYPE S3, KEY_ID 'minioadmin', SECRET 'minioadmin',
    ENDPOINT 'localhost:9000', REGION 'us-east-1',
    URL_STYLE 'path', USE_SSL false
);

ATTACH 'ducklake:postgres:dbname=ducklake_catalog host=localhost port=5432
        user=postgres password=postgres'
    AS lakehouse (DATA_PATH 's3://ducklake/', METADATA_CATALOG 'lakehouse_meta');

USE lakehouse;
SELECT * FROM cafe.products;
```

Multiple clients can read and write concurrently — snapshot isolation is handled by the catalog.

## Layout

```
docker-compose.yml           # the whole stack
infra/
  postgres/init/             # creates the ducklake_catalog database
  minio/create-buckets.sh    # one-shot bucket creation
  duckdb/
    Dockerfile               # DuckDB CLI + httpfs/postgres/ducklake/ui extensions
    lake_config.py           # shared SQL for attaching the lake
    start_ui.py              # launches the DuckDB UI attached to the lake
    entrypoint.sh            # nginx proxy (the UI only binds localhost in-container)
    seed.py / seed.sql       # one-shot demo data seed (idempotent)
examples/queries.sql         # copy-paste tour: analytics, time travel, internals
```

## Configuration

Everything is parameterized via environment variables with sane defaults — copy [.env.example](.env.example) to `.env` to override ports or credentials (useful if `5432`/`9000` are already taken on your machine).

## Reset

```sh
docker compose down -v   # nukes catalog, bucket, and UI state
docker compose up -d     # fresh lake, re-seeded
```

## Notes

- The seed job is idempotent: it guards every write, so restarting the stack won't duplicate data.
- The DuckDB UI stores its own state in a named volume; your notebooks/tabs survive restarts.
- This is a local development playground: credentials are defaults and nothing is TLS'd. Don't point it at the internet.
