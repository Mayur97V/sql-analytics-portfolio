-- ============================================================================
-- Q3: YEAR-OVER-YEAR REVENUE GROWTH BY PRODUCT CATEGORY
-- ============================================================================
-- BUSINESS QUESTION:
--   Which product categories are growing or declining year-over-year?
--   Which categories drive the most incremental revenue?
--
-- WHY IT MATTERS:
--   Category-level YoY analysis drives assortment strategy, inventory
--   planning, and marketing budget allocation. A category growing 50% YoY
--   with small absolute revenue may deserve more investment than a flat
--   category with large absolute revenue.
--
-- TECHNIQUES: CTEs, LAG window function, YoY %, RANK, CASE classification
-- ============================================================================

WITH category_yearly_revenue AS (
    SELECT
        COALESCE(ct.product_category_name_english, p.product_category_name, 'Unknown')
            AS category,
        EXTRACT(YEAR FROM o.order_purchase_timestamp)::INT AS year,
        ROUND(SUM(oi.price), 2)                            AS revenue,
        COUNT(DISTINCT o.order_id)                         AS orders,
        COUNT(DISTINCT oi.product_id)                      AS unique_products_sold
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    JOIN products p ON oi.product_id = p.product_id
    LEFT JOIN category_translation ct
        ON p.product_category_name = ct.product_category_name
    WHERE o.order_status = 'delivered'
    GROUP BY 1, 2
),

with_yoy AS (
    SELECT
        category,
        year,
        revenue,
        orders,
        unique_products_sold,
        LAG(revenue) OVER (PARTITION BY category ORDER BY year) AS prev_year_revenue,
        LAG(orders) OVER (PARTITION BY category ORDER BY year)  AS prev_year_orders
    FROM category_yearly_revenue
)

SELECT
    category,
    year,
    revenue,
    orders,
    unique_products_sold,
    prev_year_revenue,

    -- YoY revenue growth
    ROUND(
        (revenue - prev_year_revenue) / NULLIF(prev_year_revenue, 0) * 100, 1
    ) AS yoy_revenue_growth_pct,

    -- Absolute revenue change
    ROUND(revenue - COALESCE(prev_year_revenue, 0), 2) AS revenue_change_abs,

    -- YoY order growth
    ROUND(
        (orders - prev_year_orders) / NULLIF(prev_year_orders, 0) * 100, 1
    ) AS yoy_order_growth_pct,

    -- Growth classification
    CASE
        WHEN prev_year_revenue IS NULL THEN 'New Category'
        WHEN (revenue - prev_year_revenue) / NULLIF(prev_year_revenue, 0) > 0.5
            THEN 'Hypergrowth (>50%)'
        WHEN (revenue - prev_year_revenue) / NULLIF(prev_year_revenue, 0) > 0.2
            THEN 'Strong Growth (20-50%)'
        WHEN (revenue - prev_year_revenue) / NULLIF(prev_year_revenue, 0) > 0
            THEN 'Moderate Growth (0-20%)'
        WHEN (revenue - prev_year_revenue) / NULLIF(prev_year_revenue, 0) > -0.2
            THEN 'Soft Decline (0-20%)'
        ELSE 'Sharp Decline (>20%)'
    END AS growth_classification,

    -- Revenue rank within year
    RANK() OVER (PARTITION BY year ORDER BY revenue DESC) AS revenue_rank

FROM with_yoy
WHERE year >= 2017  -- Only show years where YoY comparison is possible
ORDER BY year, revenue DESC;

-- ============================================================================
-- INTERPRETATION:
--   - Hypergrowth categories with low absolute revenue = emerging opportunities
--   - Categories with declining revenue but stable orders = price compression
--   - Sharp decline categories need investigation: is it seasonal, competitive,
--     or structural?
--   - Cross-reference with margin data (not in this dataset) for profitability
--   - Revenue rank shift between years shows market share movement
-- ============================================================================
