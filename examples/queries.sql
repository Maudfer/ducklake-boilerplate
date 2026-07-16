-- Paste these into the DuckDB UI (http://localhost:4213).
-- The lake is already attached as `lakehouse` and set as the default catalog.

-- ---------------------------------------------------------------------------
-- Basics
-- ---------------------------------------------------------------------------

-- What's in the lake?
SHOW ALL TABLES;

-- Revenue by product
SELECT
    p.name,
    p.category,
    sum(o.quantity * p.price) AS revenue,
    count(*)                  AS orders
FROM cafe.orders o
JOIN cafe.products p USING (product_id)
GROUP BY ALL
ORDER BY revenue DESC;

-- Daily revenue for the last 30 days
SELECT
    ordered_at::DATE          AS day,
    sum(o.quantity * p.price) AS revenue
FROM cafe.orders o
JOIN cafe.products p USING (product_id)
GROUP BY ALL
ORDER BY day;

-- ---------------------------------------------------------------------------
-- Time travel (the fun part)
-- ---------------------------------------------------------------------------

-- Every write committed against the lake is a snapshot. List them:
SELECT * FROM ducklake_snapshots('lakehouse');

-- The seed job deleted all cancelled orders in its final snapshot.
-- They're gone now...
SELECT count(*) FROM cafe.orders WHERE status = 'cancelled';

-- ...but time travel still sees them. On a fresh stack the orders were
-- inserted in snapshot 5 (check ducklake_snapshots() if yours differ):
SELECT count(*)
FROM cafe.orders AT (VERSION => 5)
WHERE status = 'cancelled';

-- You can also travel by timestamp:
-- SELECT * FROM cafe.products AT (TIMESTAMP => now() - INTERVAL 5 MINUTE);

-- What changed between two snapshots? (insert/update/delete feed)
SELECT *
FROM ducklake_table_changes('lakehouse', 'cafe', 'orders', 0, 10)
LIMIT 20;

-- The espresso price hike, before and after:
SELECT 'before' AS version, * FROM cafe.products AT (VERSION => 5) WHERE name = 'Espresso'
UNION ALL
SELECT 'after'  AS version, * FROM cafe.products WHERE name = 'Espresso';

-- ---------------------------------------------------------------------------
-- Under the hood
-- ---------------------------------------------------------------------------

-- Which parquet files back each table? (these live in MinIO)
SELECT * FROM ducklake_table_info('lakehouse');

-- Small writes are inlined into the Postgres catalog instead of creating
-- tiny parquet files (that's why cafe.products has no files yet).
-- Flush them to parquet on demand:
-- CALL ducklake_flush_inlined_data('lakehouse');

-- Write something yourself -- it becomes a new snapshot immediately:
-- INSERT INTO cafe.orders VALUES (9001, 1, 2, 'completed', now()::TIMESTAMP);

-- Clean up old snapshots / compact small files (maintenance operations):
-- CALL ducklake_expire_snapshots('lakehouse', older_than => now() - INTERVAL 7 DAY);
-- CALL ducklake_merge_adjacent_files('lakehouse');
