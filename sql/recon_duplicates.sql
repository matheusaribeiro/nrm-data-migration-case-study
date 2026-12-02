-- =====================================================================
-- recon_duplicates.sql  (NRM-10 / NRM-11 · finds NRM-17)
-- Rule: purchase_order_id is unique (0 duplicates).
-- =====================================================================

-- 1) How many duplicate keys, and which load batch created them?
SELECT count(DISTINCT purchase_order_id) AS duplicated_po_ids,
       string_agg(DISTINCT load_batch, ', ') FILTER (WHERE load_batch LIKE '%rerun%') AS source_batch
FROM cloud_target.purchase_orders
WHERE purchase_order_id IN (
    SELECT purchase_order_id
    FROM cloud_target.purchase_orders
    GROUP BY purchase_order_id
    HAVING count(*) > 1
);

-- 2) Business impact: open-PO value, legacy vs cloud
SELECT (SELECT sum(po_value) FROM legacy_hive.purchase_orders  WHERE status = 'OPEN') AS legacy_open_po_value,
       (SELECT sum(po_value) FROM cloud_target.purchase_orders WHERE status = 'OPEN') AS cloud_open_po_value,
       round(100.0 * ((SELECT sum(po_value) FROM cloud_target.purchase_orders WHERE status = 'OPEN')
                    / (SELECT sum(po_value) FROM legacy_hive.purchase_orders  WHERE status = 'OPEN') - 1), 2)
                                                                               AS inflation_pct;
