-- Demo dataset: a small coffee shop.
--
-- Every statement below commits as its own DuckLake snapshot, so after
-- seeding you can time-travel through the history of the lake:
--   snapshot N   : schema + empty tables
--   snapshot N+1 : product catalog loaded
--   snapshot N+2 : 500 orders loaded (some cancelled)
--   snapshot N+3 : espresso price hike
--   snapshot N+4 : cancelled orders purged
--
-- All writes are guarded so re-running this script is a no-op.

CREATE SCHEMA IF NOT EXISTS cafe;

CREATE TABLE IF NOT EXISTS cafe.products (
    product_id INTEGER,
    name       VARCHAR,
    category   VARCHAR,
    price      DECIMAL(6, 2)
);

CREATE TABLE IF NOT EXISTS cafe.orders (
    order_id   INTEGER,
    product_id INTEGER,
    quantity   INTEGER,
    status     VARCHAR,
    ordered_at TIMESTAMP
);

-- Snapshot: product catalog
INSERT INTO cafe.products
SELECT *
FROM (
    VALUES
        (1, 'Espresso',     'coffee', 2.50),
        (2, 'Cappuccino',   'coffee', 4.00),
        (3, 'Flat White',   'coffee', 4.25),
        (4, 'Cold Brew',    'coffee', 4.50),
        (5, 'Matcha Latte', 'tea',    5.00),
        (6, 'Chai',         'tea',    3.75),
        (7, 'Croissant',    'food',   3.25),
        (8, 'Banana Bread', 'food',   3.50)
) AS v(product_id, name, category, price)
WHERE (SELECT count(*) FROM cafe.products) = 0;

-- Snapshot: 500 orders spread over the last 30 days, ~6% cancelled
INSERT INTO cafe.orders
SELECT
    i + 1                                                    AS order_id,
    1 + CAST(floor(random() * 8) AS INTEGER)                 AS product_id,
    1 + CAST(floor(random() * 3) AS INTEGER)                 AS quantity,
    CASE WHEN random() < 0.06 THEN 'cancelled'
         ELSE 'completed' END                                AS status,
    now()::TIMESTAMP
        - to_minutes(CAST(floor(random() * 43200) AS BIGINT)) AS ordered_at
FROM range(500) AS t(i)
WHERE (SELECT count(*) FROM cafe.orders) = 0;

-- Snapshot: the espresso price hike of last Tuesday
UPDATE cafe.products
SET price = 2.90
WHERE name = 'Espresso' AND price = 2.50;

-- Snapshot: ops purged the cancelled orders...
-- (...but time travel still sees them -- try the queries in the README)
DELETE FROM cafe.orders WHERE status = 'cancelled';
