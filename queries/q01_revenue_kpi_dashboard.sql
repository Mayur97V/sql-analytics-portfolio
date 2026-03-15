-- ============================================================================
-- Q1: EXECUTIVE REVENUE KPI DASHBOARD
-- ============================================================================
-- BUSINESS QUESTION:
--   What are the key revenue metrics by month, and how do they trend?
--   This query powers a monthly executive summary showing total revenue,
--   order volume, AOV, unique customers, and revenue per customer —
--   with month-over-month growth rates.
--
-- TECHNIQUES: CTEs, aggregation, LAG window function, percentage change
-- ============================================================================

WITH monthly_metrics AS (
    SELECT
        DATE_TRUNC('month', o.order_purchase_timestamp)::DATE  AS month,
        COUNT(DISTINCT o.order_id)                              AS total_orders,
        COUNT(DISTINCT c.customer_unique_id)                    AS unique_customers,
        ROUND(SUM(oi.price + oi.freight_value), 2)             AS total_revenue,
        ROUND(SUM(oi.price), 2)                                AS product_revenue,
        ROUND(SUM(oi.freight_value), 2)                        AS freight_revenue,
        ROUND(AVG(oi.price + oi.freight_value), 2)             AS avg_item_value
    FROM orders o
    JOIN customers c ON o.customer_id = c.customer_id
    JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY 1
),

with_growth AS (
    SELECT
        month,
        total_orders,
        unique_customers,
        total_revenue,
        product_revenue,
        freight_revenue,
        ROUND(total_revenue / NULLIF(total_orders, 0), 2)       AS avg_order_value,
        ROUND(total_revenue / NULLIF(unique_customers, 0), 2)   AS revenue_per_customer,
        avg_item_value,

        -- Month-over-month growth
        LAG(total_revenue) OVER (ORDER BY month)                 AS prev_month_revenue,
        LAG(total_orders) OVER (ORDER BY month)                  AS prev_month_orders,
        LAG(unique_customers) OVER (ORDER BY month)              AS prev_month_customers
    FROM monthly_metrics
)

SELECT
    month,
    total_orders,
    unique_customers,
    total_revenue,
    product_revenue,
    freight_revenue,
    avg_order_value,
    revenue_per_customer,

    -- Revenue growth rate
    ROUND(
        (total_revenue - prev_month_revenue) / NULLIF(prev_month_revenue, 0) * 100, 1
    ) AS revenue_growth_pct,

    -- Order growth rate
    ROUND(
        (total_orders - prev_month_orders) / NULLIF(prev_month_orders, 0) * 100, 1
    ) AS order_growth_pct,

    -- Customer growth rate
    ROUND(
        (unique_customers - prev_month_customers) / NULLIF(prev_month_customers, 0) * 100, 1
    ) AS customer_growth_pct

FROM with_growth
ORDER BY month;

-- ============================================================================
-- INTERPRETATION:
--   - This output maps directly to a Power BI or Tableau executive dashboard
--   - MoM growth rates let leadership spot acceleration or deceleration quickly
--   - Revenue per customer trending down while total revenue grows = volume-driven
--     growth (healthy), but declining per-customer value may need investigation
--   - Freight as a % of total revenue signals logistics cost exposure
-- ============================================================================
