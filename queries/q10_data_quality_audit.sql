-- ============================================================================
-- Q10: DATA QUALITY AUDIT
-- ============================================================================
-- BUSINESS QUESTION:
--   How clean is this dataset? What are the null rates, orphan records,
--   duplicate risks, and logical inconsistencies?
--
-- WHY IT MATTERS:
--   Every analysis is only as good as the data underneath it. Running a
--   data quality audit BEFORE building dashboards or models is non-negotiable.
--   This is the kind of query a senior data analyst runs on day one of a new
--   project — and it's the kind of discipline that separates analysts who
--   get trusted with important work from those who don't.
--
-- TECHNIQUES: NULL analysis, referential integrity, date logic, UNION ALL
-- ============================================================================

-- ─────────────────────────────────────────────────────────────────────────────
-- SECTION 1: NULL RATE ANALYSIS PER TABLE
-- ─────────────────────────────────────────────────────────────────────────────

SELECT 'orders' AS table_name, 'order_approved_at' AS column_name,
    COUNT(*) AS total_rows,
    SUM(CASE WHEN order_approved_at IS NULL THEN 1 ELSE 0 END) AS null_count,
    ROUND(SUM(CASE WHEN order_approved_at IS NULL THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2)
        AS null_pct
FROM orders

UNION ALL

SELECT 'orders', 'order_delivered_carrier_date',
    COUNT(*),
    SUM(CASE WHEN order_delivered_carrier_date IS NULL THEN 1 ELSE 0 END),
    ROUND(SUM(CASE WHEN order_delivered_carrier_date IS NULL THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2)
FROM orders

UNION ALL

SELECT 'orders', 'order_delivered_customer_date',
    COUNT(*),
    SUM(CASE WHEN order_delivered_customer_date IS NULL THEN 1 ELSE 0 END),
    ROUND(SUM(CASE WHEN order_delivered_customer_date IS NULL THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2)
FROM orders

UNION ALL

SELECT 'products', 'product_category_name',
    COUNT(*),
    SUM(CASE WHEN product_category_name IS NULL THEN 1 ELSE 0 END),
    ROUND(SUM(CASE WHEN product_category_name IS NULL THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2)
FROM products

UNION ALL

SELECT 'order_reviews', 'review_comment_message',
    COUNT(*),
    SUM(CASE WHEN review_comment_message IS NULL THEN 1 ELSE 0 END),
    ROUND(SUM(CASE WHEN review_comment_message IS NULL THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2)
FROM order_reviews

ORDER BY null_pct DESC;


-- ─────────────────────────────────────────────────────────────────────────────
-- SECTION 2: REFERENTIAL INTEGRITY CHECKS (Orphan Records)
-- ─────────────────────────────────────────────────────────────────────────────

SELECT 'order_items → orders' AS relationship,
    'order_items with no matching order' AS issue,
    COUNT(*) AS orphan_count
FROM order_items oi
LEFT JOIN orders o ON oi.order_id = o.order_id
WHERE o.order_id IS NULL

UNION ALL

SELECT 'order_items → products',
    'order_items referencing non-existent products',
    COUNT(*)
FROM order_items oi
LEFT JOIN products p ON oi.product_id = p.product_id
WHERE p.product_id IS NULL

UNION ALL

SELECT 'order_items → sellers',
    'order_items referencing non-existent sellers',
    COUNT(*)
FROM order_items oi
LEFT JOIN sellers s ON oi.seller_id = s.seller_id
WHERE s.seller_id IS NULL

UNION ALL

SELECT 'orders → customers',
    'orders referencing non-existent customers',
    COUNT(*)
FROM orders o
LEFT JOIN customers c ON o.customer_id = c.customer_id
WHERE c.customer_id IS NULL

UNION ALL

SELECT 'order_payments → orders',
    'payments with no matching order',
    COUNT(*)
FROM order_payments op
LEFT JOIN orders o ON op.order_id = o.order_id
WHERE o.order_id IS NULL;


-- ─────────────────────────────────────────────────────────────────────────────
-- SECTION 3: LOGICAL CONSISTENCY CHECKS
-- ─────────────────────────────────────────────────────────────────────────────

SELECT 'Delivered before approved' AS check_name,
    COUNT(*) AS issue_count,
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM orders), 4) AS issue_pct
FROM orders
WHERE order_delivered_customer_date < order_approved_at
  AND order_delivered_customer_date IS NOT NULL
  AND order_approved_at IS NOT NULL

UNION ALL

SELECT 'Delivered before shipped',
    COUNT(*),
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM orders), 4)
FROM orders
WHERE order_delivered_customer_date < order_delivered_carrier_date
  AND order_delivered_customer_date IS NOT NULL
  AND order_delivered_carrier_date IS NOT NULL

UNION ALL

SELECT 'Negative item price',
    COUNT(*),
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM order_items), 4)
FROM order_items
WHERE price < 0

UNION ALL

SELECT 'Zero item price',
    COUNT(*),
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM order_items), 4)
FROM order_items
WHERE price = 0

UNION ALL

SELECT 'Negative freight value',
    COUNT(*),
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM order_items), 4)
FROM order_items
WHERE freight_value < 0

UNION ALL

SELECT 'Review score out of range (not 1-5)',
    COUNT(*),
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM order_reviews), 4)
FROM order_reviews
WHERE review_score NOT BETWEEN 1 AND 5

UNION ALL

SELECT 'Payment value <= 0',
    COUNT(*),
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM order_payments), 4)
FROM order_payments
WHERE payment_value <= 0;


-- ─────────────────────────────────────────────────────────────────────────────
-- SECTION 4: ORDER STATUS DISTRIBUTION (Sanity Check)
-- ─────────────────────────────────────────────────────────────────────────────

SELECT
    order_status,
    COUNT(*) AS order_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS pct
FROM orders
GROUP BY order_status
ORDER BY order_count DESC;


-- ─────────────────────────────────────────────────────────────────────────────
-- SECTION 5: PAYMENT vs ORDER VALUE RECONCILIATION
-- ─────────────────────────────────────────────────────────────────────────────

WITH order_totals AS (
    SELECT
        order_id,
        ROUND(SUM(price + freight_value), 2) AS item_total
    FROM order_items
    GROUP BY order_id
),

payment_totals AS (
    SELECT
        order_id,
        ROUND(SUM(payment_value), 2) AS payment_total
    FROM order_payments
    GROUP BY order_id
)

SELECT
    'Payment vs Item Value Mismatch' AS check_name,
    COUNT(*) AS total_orders_compared,
    SUM(CASE
        WHEN ABS(ot.item_total - pt.payment_total) > 1.00 THEN 1 ELSE 0
    END) AS mismatch_count,
    ROUND(
        SUM(CASE WHEN ABS(ot.item_total - pt.payment_total) > 1.00 THEN 1 ELSE 0 END)
        * 100.0 / COUNT(*), 2
    ) AS mismatch_pct,
    ROUND(AVG(ABS(ot.item_total - pt.payment_total)), 2) AS avg_discrepancy,
    ROUND(MAX(ABS(ot.item_total - pt.payment_total)), 2) AS max_discrepancy
FROM order_totals ot
JOIN payment_totals pt ON ot.order_id = pt.order_id;

-- ============================================================================
-- INTERPRETATION:
--   Section 1: Null rates above 5% in critical columns need documentation.
--     Null delivery dates on non-delivered orders are expected. Null category
--     names mean uncategorized products — affects any category-level analysis.
--
--   Section 2: Any orphan count > 0 means referential integrity is broken.
--     This must be fixed before building any JOINs in production.
--
--   Section 3: "Delivered before approved" = data pipeline issue or timezone
--     problem. "Zero price" items may be gifts/samples — confirm with business.
--
--   Section 4: Distribution of statuses tells you how complete the data is.
--     If 97% are "delivered", the dataset is mature. High "processing" = recent.
--
--   Section 5: Payment vs item mismatch > 5% = accounting risk. Common causes:
--     discounts not reflected in item price, vouchers, or installment rounding.
--
--   RUN THIS AUDIT FIRST on any new dataset. Document findings in your
--   project wiki before building any downstream analysis.
-- ============================================================================
