-- =====================================================================
-- NRM – Northline Retail Data Migration (portfolio case study)
-- 01_setup_legacy_and_cloud.sql
--
-- Builds two schemas in PostgreSQL:
--   legacy_hive   -> simulates the on-prem Hadoop/Hive tables (source of truth)
--   cloud_target  -> simulates the migrated Azure Databricks tables
--
-- All data is synthetic and generated here (fixed random seed, so every run
-- gives the same numbers). Four defects are planted on purpose in
-- cloud_target so the reconciliation scripts can find them:
--   NRM-15  inventory_snapshot: 245 WH-07 rows missing on load_date 2026-11-24
--   NRM-16  sales_daily: sale_ts stored in UTC instead of America/Toronto
--   NRM-17  purchase_orders: 37 duplicate purchase_order_id from a rerun
--   NRM-18  suppliers: 12 supplier_id values with trailing spaces
--
-- Run: psql -d <your_db> -f 01_setup_legacy_and_cloud.sql
-- =====================================================================

DROP SCHEMA IF EXISTS legacy_hive  CASCADE;
DROP SCHEMA IF EXISTS cloud_target CASCADE;
CREATE SCHEMA legacy_hive;
CREATE SCHEMA cloud_target;

SELECT setseed(0.42);   -- deterministic "random" data

-- ---------------------------------------------------------------------
-- 1. suppliers (60 suppliers)
-- ---------------------------------------------------------------------
CREATE TABLE legacy_hive.suppliers (
    supplier_id   varchar(10) PRIMARY KEY,
    supplier_name varchar(60) NOT NULL,
    country       varchar(20) NOT NULL
);

INSERT INTO legacy_hive.suppliers
SELECT 'SUP-' || lpad(s::text, 3, '0'),
       'Supplier ' || chr(64 + ((s - 1) % 26) + 1) || ' ' || s,
       (ARRAY['Canada','USA','Mexico','China','Vietnam'])[1 + (s % 5)]
FROM generate_series(1, 60) AS s;

-- ---------------------------------------------------------------------
-- 2. inventory_snapshot (3 daily loads x 48,210 rows, 10 warehouses)
-- ---------------------------------------------------------------------
CREATE TABLE legacy_hive.inventory_snapshot (
    load_date     date        NOT NULL,
    warehouse_id  varchar(6)  NOT NULL,
    item_id       varchar(10) NOT NULL,
    qty_on_hand   integer     NOT NULL,
    unit_cost     numeric(10,2) NOT NULL,
    PRIMARY KEY (load_date, warehouse_id, item_id)
);

INSERT INTO legacy_hive.inventory_snapshot
SELECT d::date,
       'WH-' || lpad((((i - 1) % 10) + 1)::text, 2, '0'),
       'ITM-' || lpad(((i - 1) / 10 + 1)::text, 5, '0'),
       (random() * 500)::int,
       round((5 + random() * 95)::numeric, 2)
FROM generate_series(date '2026-11-22', date '2026-11-24', interval '1 day') AS d,
     generate_series(1, 48210) AS i;

-- ---------------------------------------------------------------------
-- 3. sales_daily (transactions, 2026-11-15 to 2026-11-29, local ET time)
-- ---------------------------------------------------------------------
CREATE TABLE legacy_hive.sales_daily (
    sale_id   bigint PRIMARY KEY,
    store_id  varchar(8)  NOT NULL,
    sale_ts   timestamp   NOT NULL,   -- America/Toronto local time
    amount    numeric(10,2) NOT NULL
);

-- Store hours 08:00–23:59; late-evening share is higher on Fri/Sat (e.g. Black Friday 2026-11-27)
INSERT INTO legacy_hive.sales_daily
SELECT row_number() OVER (),
       'ST-' || lpad((1 + (random() * 39)::int)::text, 3, '0'),
       d + make_interval(
             hours => CASE WHEN random() < 0.035 + 0.022 * (extract(dow FROM d) IN (5, 6))::int
                           THEN 19 + (random() * 3.99)::int          -- 19:00–22:59
                           ELSE 8  + (random() * 10.99)::int END,    -- 08:00–18:59
             mins  => (random() * 59)::int),
       round((5 + random() * 145)::numeric, 2)
FROM generate_series(date '2026-11-15', date '2026-11-29', interval '1 day') AS d,
     generate_series(1, 3000) AS n;

-- ---------------------------------------------------------------------
-- 4. purchase_orders (5,000 POs)
-- ---------------------------------------------------------------------
CREATE TABLE legacy_hive.purchase_orders (
    purchase_order_id varchar(12) PRIMARY KEY,
    supplier_id       varchar(10) NOT NULL,
    order_date        date        NOT NULL,
    expected_date     date        NOT NULL,
    status            varchar(10) NOT NULL,   -- OPEN / RECEIVED
    po_value          numeric(12,2) NOT NULL,
    load_batch        varchar(30) NOT NULL
);

INSERT INTO legacy_hive.purchase_orders
SELECT 'PO-' || lpad(p::text, 6, '0'),
       'SUP-' || lpad((1 + (random() * 59)::int)::text, 3, '0'),
       od,
       od + (7 + (random() * 21)::int),
       CASE WHEN od > date '2026-10-15' THEN 'OPEN' ELSE 'RECEIVED' END,
       round((500 + random() * 9500)::numeric, 2),
       '2026-11-25 initial'
FROM (SELECT p, date '2026-08-01' + (random() * 115)::int AS od
      FROM generate_series(1, 5000) AS p) x;

-- =====================================================================
-- CLOUD TARGET: copy of legacy, with the planted defects
-- =====================================================================

-- suppliers: NRM-18 -> 12 supplier_id values get a trailing space
CREATE TABLE cloud_target.suppliers AS
SELECT CASE WHEN supplier_id IN (SELECT supplier_id FROM legacy_hive.suppliers
                                 ORDER BY supplier_id OFFSET 48 LIMIT 12)
            THEN supplier_id || ' ' ELSE supplier_id END AS supplier_id,
       supplier_name,
       country
FROM legacy_hive.suppliers;

-- inventory_snapshot: NRM-15 -> 245 WH-07 rows dropped on 2026-11-24
CREATE TABLE cloud_target.inventory_snapshot AS
SELECT * FROM legacy_hive.inventory_snapshot
WHERE NOT (load_date = date '2026-11-24'
           AND warehouse_id = 'WH-07'
           AND item_id > 'ITM-04576');   -- last 245 items of WH-07

-- sales_daily: NRM-16 -> timestamps written in UTC (+5h vs Toronto in November)
CREATE TABLE cloud_target.sales_daily AS
SELECT sale_id, store_id, sale_ts + interval '5 hours' AS sale_ts, amount
FROM legacy_hive.sales_daily;

-- purchase_orders: NRM-17 -> 37 POs reloaded by the 2026-11-25 rerun
CREATE TABLE cloud_target.purchase_orders AS
SELECT * FROM legacy_hive.purchase_orders;

INSERT INTO cloud_target.purchase_orders
SELECT purchase_order_id, supplier_id, order_date, expected_date, status, po_value,
       '2026-11-25 rerun'
FROM legacy_hive.purchase_orders
WHERE status = 'OPEN'
ORDER BY abs(po_value - 1915), purchase_order_id
LIMIT 37;

-- Quick check
SELECT 'legacy_hive'  AS schema, table_name FROM information_schema.tables WHERE table_schema = 'legacy_hive'
UNION ALL
SELECT 'cloud_target', table_name FROM information_schema.tables WHERE table_schema = 'cloud_target'
ORDER BY 1, 2;
