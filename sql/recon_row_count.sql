-- =====================================================================
-- recon_row_count.sql  (NRM-10 / NRM-11 · finds NRM-15)
-- Rule: row count per load must match legacy exactly (0% variance).
-- Drill-down shows WHERE the gap is (by warehouse).
-- =====================================================================

-- 1) Row count per load date
WITH legacy AS (
    SELECT load_date, count(*) AS legacy_rows
    FROM legacy_hive.inventory_snapshot GROUP BY load_date
), cloud AS (
    SELECT load_date, count(*) AS cloud_rows
    FROM cloud_target.inventory_snapshot GROUP BY load_date
)
SELECT l.load_date,
       l.legacy_rows,
       coalesce(c.cloud_rows, 0)                                   AS cloud_rows,
       coalesce(c.cloud_rows, 0) - l.legacy_rows                   AS diff,
       round(100.0 * (coalesce(c.cloud_rows, 0) - l.legacy_rows) / l.legacy_rows, 2) AS diff_pct,
       CASE WHEN coalesce(c.cloud_rows, 0) = l.legacy_rows THEN 'PASS' ELSE 'FAIL' END AS result
FROM legacy l
LEFT JOIN cloud c USING (load_date)
ORDER BY l.load_date;

-- 2) Drill-down for 2026-11-24: which warehouse lost rows?
SELECT l.warehouse_id,
       count(*)                     AS legacy_rows,
       count(c.item_id)             AS cloud_rows,
       count(*) - count(c.item_id)  AS missing_rows
FROM legacy_hive.inventory_snapshot l
LEFT JOIN cloud_target.inventory_snapshot c
       ON  c.load_date    = l.load_date
       AND c.warehouse_id = l.warehouse_id
       AND c.item_id      = l.item_id
WHERE l.load_date = date '2026-11-24'
GROUP BY l.warehouse_id
HAVING count(*) <> count(c.item_id)
ORDER BY missing_rows DESC;
