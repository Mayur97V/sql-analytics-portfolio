-- ============================================================================
-- Q4: REPEAT PURCHASE & CROSS-SELL ANALYSIS
-- ============================================================================
-- BUSINESS QUESTION:
--   What percentage of customers make repeat purchases? Which product
--   categories are most commonly bought together by the same customer?
--
-- WHY IT MATTERS:
--   Repeat purchase rate directly predicts LTV. Cross-sell patterns inform
--   recommendation engines, bundling strategy, and email marketing triggers.
--   Most e-commerce businesses make their profit on repeat orders, not first.
--
-- TECHNIQUES: Self-join, DISTINCT counting, cross-category analysis
-- ============================================================================

-- Part A: Repeat purchase rates
WITH customer_orders AS (
    SELECT
        c.customer_unique_id,
        COUNT(DISTINCT o.order_id) AS order_count,
        MIN(o.order_purchase_timestamp) AS first_order,
        MAX(o.order_purchase_timestamp) AS last_order,
        ROUND(SUM(oi.price), 2) AS total_spent
    FROM orders o
    JOIN customers c ON o.customer_id = c.customer_id
    JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY 1
)

SELECT
    'Repeat Purchase Summary' AS analysis,
    COUNT(*) AS total_customers,
    SUM(CASE WHEN order_count = 1 THEN 1 ELSE 0 END) AS one_time_buyers,
    SUM(CASE WHEN order_count >= 2 THEN 1 ELSE 0 END) AS repeat_buyers,
    SUM(CASE WHEN order_count >= 3 THEN 1 ELSE 0 END) AS loyal_buyers_3plus,
    ROUND(
        SUM(CASE WHEN order_count >= 2 THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2
    ) AS repeat_rate_pct,

    -- Revenue concentration
    ROUND(
        SUM(CASE WHEN order_count >= 2 THEN total_spent ELSE 0 END) * 100.0
        / SUM(total_spent), 2
    ) AS repeat_buyer_revenue_share_pct,

    -- Average metrics by buyer type
    ROUND(AVG(CASE WHEN order_count = 1 THEN total_spent END), 2)
        AS avg_spend_one_time,
    ROUND(AVG(CASE WHEN order_count >= 2 THEN total_spent END), 2)
        AS avg_spend_repeat

FROM customer_orders;


-- Part B: Cross-category purchase patterns (self-join)
-- Which category pairs are most commonly bought by the same customer?

WITH customer_categories AS (
    SELECT DISTINCT
        c.customer_unique_id,
        COALESCE(ct.product_category_name_english, p.product_category_name) AS category
    FROM orders o
    JOIN customers c ON o.customer_id = c.customer_id
    JOIN order_items oi ON o.order_id = oi.order_id
    JOIN products p ON oi.product_id = p.product_id
    LEFT JOIN category_translation ct
        ON p.product_category_name = ct.product_category_name
    WHERE o.order_status = 'delivered'
      AND p.product_category_name IS NOT NULL
),

-- Self-join to find category pairs per customer
category_pairs AS (
    SELECT
        a.category AS category_a,
        b.category AS category_b,
        COUNT(DISTINCT a.customer_unique_id) AS shared_customers
    FROM customer_categories a
    JOIN customer_categories b
        ON a.customer_unique_id = b.customer_unique_id
        AND a.category < b.category  -- Avoid duplicates and self-pairs
    GROUP BY 1, 2
)

SELECT
    category_a,
    category_b,
    shared_customers,
    RANK() OVER (ORDER BY shared_customers DESC) AS pair_rank
FROM category_pairs
WHERE shared_customers >= 10  -- Filter noise
ORDER BY shared_customers DESC
LIMIT 25;

-- ============================================================================
-- INTERPRETATION:
--   Part A:
--   - Industry benchmark for e-commerce repeat rate: 20-40%
--   - If repeat buyers generate >50% of revenue with <20% of customers,
--     retention investment has high ROI
--   - Large gap between one-time and repeat avg spend = strong LTV signal
--
--   Part B:
--   - Top category pairs are candidates for cross-sell campaigns
--   - If "electronics" and "computers_accessories" co-occur heavily,
--     bundle promotions or "frequently bought together" features will convert
--   - Low-overlap categories may indicate distinct customer segments
-- ============================================================================
