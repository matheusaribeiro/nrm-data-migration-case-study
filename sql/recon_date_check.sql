-- =====================================================================
-- recon_date_check.sql  (NRM-10 / NRM-11 · finds NRM-16)
-- Rule: timestamps in America/Toronto, so daily totals match legacy.
-- =====================================================================

-- 1) MIN/MAX sale time per day: legacy stays within store hours (08:00–23:59); UTC data shows sales after midnight
SELECT 'legacy_hive'  AS source, min(sale_ts::time) AS first_sale, max(sale_ts::time) AS last_sale
FROM legacy_hive.sales_daily
UNION ALL
SELECT 'cloud_target', min(sale_ts::time), max(sale_ts::time)
FROM cloud_target.sales_daily;

-- 2) Daily sales totals, legacy vs cloud (2026-11-16 to 2026-11-29)
WITH legacy AS (
    SELECT sale_ts::date AS sale_date, sum(amount) AS legacy_amount
    FROM legacy_hive.sales_daily GROUP BY 1
), cloud AS (
    SELECT sale_ts::date AS sale_date, sum(amount) AS cloud_amount
    FROM cloud_target.sales_daily GROUP BY 1
)
SELECT l.sale_date,
       to_char(l.sale_date, 'Dy')                                    AS weekday,
       l.legacy_amount,
       c.cloud_amount,
       round(100.0 * (c.cloud_amount - l.legacy_amount) / l.legacy_amount, 2) AS diff_pct,
       CASE WHEN abs(c.cloud_amount - l.legacy_amount) <= 0.0001 * l.legacy_amount
            THEN 'PASS' ELSE 'FAIL' END                              AS result
FROM legacy l
JOIN cloud c USING (sale_date)
WHERE l.sale_date BETWEEN date '2026-11-16' AND date '2026-11-29'
ORDER BY l.sale_date;
