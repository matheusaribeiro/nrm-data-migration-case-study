-- =====================================================================
-- recon_summary.sql  (NRM-10 / NRM-11)
-- One-screen pass/fail report for every validation rule in NRM-9.
-- Each FAIL is logged as a Jira bug (see the bug_ref column).
-- =====================================================================

WITH checks AS (

    -- Rule 1: row count (0% variance)
    SELECT 1 AS ord, 'inventory_snapshot' AS table_name, 'Row count, load 2026-11-24' AS rule,
           (SELECT count(*) FROM legacy_hive.inventory_snapshot  WHERE load_date = '2026-11-24')::numeric AS legacy_value,
           (SELECT count(*) FROM cloud_target.inventory_snapshot WHERE load_date = '2026-11-24')::numeric AS cloud_value,
           0::numeric AS tolerance_pct, 'NRM-15' AS bug_ref
    UNION ALL
    SELECT 2, 'sales_daily', 'Row count',
           (SELECT count(*) FROM legacy_hive.sales_daily), (SELECT count(*) FROM cloud_target.sales_daily), 0, NULL
    UNION ALL
    SELECT 3, 'purchase_orders', 'Row count',
           (SELECT count(*) FROM legacy_hive.purchase_orders), (SELECT count(*) FROM cloud_target.purchase_orders), 0, 'NRM-17'
    UNION ALL
    SELECT 4, 'suppliers', 'Row count',
           (SELECT count(*) FROM legacy_hive.suppliers), (SELECT count(*) FROM cloud_target.suppliers), 0, NULL

    -- Rule 2: control totals on key measures (±0.01%)
    UNION ALL
    SELECT 5, 'inventory_snapshot', 'Control total: qty_on_hand, 2026-11-24',
           (SELECT sum(qty_on_hand) FROM legacy_hive.inventory_snapshot  WHERE load_date = '2026-11-24'),
           (SELECT sum(qty_on_hand) FROM cloud_target.inventory_snapshot WHERE load_date = '2026-11-24'), 0.01, 'NRM-15'
    UNION ALL
    SELECT 6, 'sales_daily', 'Control total: amount (all days)',
           (SELECT sum(amount) FROM legacy_hive.sales_daily), (SELECT sum(amount) FROM cloud_target.sales_daily), 0.01, NULL
    UNION ALL
    SELECT 7, 'purchase_orders', 'Control total: open PO value',
           (SELECT sum(po_value) FROM legacy_hive.purchase_orders  WHERE status = 'OPEN'),
           (SELECT sum(po_value) FROM cloud_target.purchase_orders WHERE status = 'OPEN'), 0.01, 'NRM-17'

    -- Rule 3: time zone — sales on 2026-11-27 (Black Friday) by local date
    UNION ALL
    SELECT 8, 'sales_daily', 'Daily total by local date, 2026-11-27',
           (SELECT sum(amount) FROM legacy_hive.sales_daily  WHERE sale_ts::date = '2026-11-27'),
           (SELECT sum(amount) FROM cloud_target.sales_daily WHERE sale_ts::date = '2026-11-27'), 0.01, 'NRM-16'

    -- Rule 4: null checks on key columns (expect 0)
    UNION ALL
    SELECT 9, 'inventory_snapshot', 'Nulls in key columns',
           0, (SELECT count(*) FROM cloud_target.inventory_snapshot
               WHERE warehouse_id IS NULL OR item_id IS NULL OR qty_on_hand IS NULL), 0, NULL

    -- Rule 5: duplicate keys (expect 0)
    UNION ALL
    SELECT 10, 'purchase_orders', 'Duplicate purchase_order_id',
           0, (SELECT count(*) FROM (SELECT purchase_order_id FROM cloud_target.purchase_orders
                                     GROUP BY 1 HAVING count(*) > 1) d), 0, 'NRM-17'

    -- Rule 6: join integrity — POs whose supplier is not found (expect 0)
    UNION ALL
    SELECT 11, 'suppliers', 'POs with no matching supplier',
           (SELECT count(*) FROM legacy_hive.purchase_orders po
            LEFT JOIN legacy_hive.suppliers s USING (supplier_id) WHERE s.supplier_id IS NULL),
           (SELECT count(*) FROM cloud_target.purchase_orders po
            LEFT JOIN cloud_target.suppliers s USING (supplier_id) WHERE s.supplier_id IS NULL), 0, 'NRM-18'
)
SELECT table_name,
       rule,
       legacy_value,
       cloud_value,
       cloud_value - legacy_value AS diff,
       CASE WHEN legacy_value = 0 THEN NULL
            ELSE round(100.0 * (cloud_value - legacy_value) / legacy_value, 2) END AS diff_pct,
       CASE WHEN legacy_value = cloud_value
              OR (legacy_value <> 0 AND abs(cloud_value - legacy_value) <= tolerance_pct / 100 * abs(legacy_value))
            THEN 'PASS' ELSE 'FAIL' END AS result,
       CASE WHEN legacy_value = cloud_value
              OR (legacy_value <> 0 AND abs(cloud_value - legacy_value) <= tolerance_pct / 100 * abs(legacy_value))
            THEN '' ELSE bug_ref END AS bug_ref
FROM checks
ORDER BY ord;
