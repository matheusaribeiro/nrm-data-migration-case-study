-- =====================================================================
-- recon_supplier_join.sql  (NRM-12 / NRM-13 · explains NRM-18, UAT TC-07)
-- Rule: every purchase order finds its supplier name (no orphan joins).
-- =====================================================================

-- 1) Suppliers that show a blank name in the Supplier Delay report
SELECT DISTINCT po.supplier_id,
       s.supplier_name                                   AS name_in_cloud
FROM cloud_target.purchase_orders po
LEFT JOIN cloud_target.suppliers s ON s.supplier_id = po.supplier_id
WHERE s.supplier_name IS NULL
ORDER BY po.supplier_id;

-- 2) Root cause: supplier_id values with leading/trailing spaces
SELECT '"' || supplier_id || '"'         AS supplier_id_quoted,
       length(supplier_id)               AS id_length,
       supplier_name
FROM cloud_target.suppliers
WHERE supplier_id <> trim(supplier_id)
ORDER BY supplier_id;
