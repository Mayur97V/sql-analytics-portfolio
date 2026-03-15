-- ============================================================================
-- Q7: CUSTOMER LIFETIME VALUE (CLV) ESTIMATION
-- ============================================================================
-- BUSINESS QUESTION:
--   What is the estimated lifetime value of customers by acquisition cohort?
--   How does cumulative revenue build over time per cohort?
--
-- WHY IT MATTERS:
--   CLV determines how much you can afford to spend on customer acquisition.
--   If CLV = $150 and CAC = $50, the business is healthy. If they converge,
--   growth becomes unprofitable. Cohort-level CLV shows whether newer
--   customers are more or less valuable than older ones.
--
-- TECHNIQUES: Cohort analysis, cumulative sums, window functions
-- ============================================================================

WITH customer_cohort AS (
    SELECT
        c.customer_unique_id,
        DATE_TRUNC('month', MIN(o.order_purchase_timestamp))::DATE AS cohort_month
    FROM orders o
    JOIN customers c ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
    GROUP BY 1
),

customer_monthly_revenue AS (
    SELECT
        c.customer_unique_id,
        DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS order_month,
        SUM(oi.price + oi.freight_value) AS monthly_revenue
    FROM orders o
    JOIN customers c ON o.customer_id = c.customer_id
    JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY 1, 2
),

cohort_monthly_metrics AS (
    SELECT
        cc.cohort_month,
        (EXTRACT(YEAR FROM cmr.order_month) - EXTRACT(YEAR FROM cc.cohort_month)) * 12
            + (EXTRACT(MONTH FROM cmr.order_month) - EXTRACT(MONTH FROM cc.cohort_month))
            AS months_since_first,
        COUNT(DISTINCT cmr.customer_unique_id) AS active_customers,
        ROUND(SUM(cmr.monthly_revenue), 2) AS cohort_revenue
    FROM customer_cohort cc
    JOIN customer_monthly_revenue cmr ON cc.customer_unique_id = cmr.customer_unique_id
    GROUP BY 1, 2
),

cohort_sizes AS (
    SELECT cohort_month, COUNT(*) AS cohort_size
    FROM customer_cohort
    GROUP BY 1
)

SELECT
    cmm.cohort_month,
    cs.cohort_size,
    cmm.months_since_first,
    cmm.active_customers,
    cmm.cohort_revenue,

    -- Cumulative revenue per cohort over time
    SUM(cmm.cohort_revenue) OVER (
        PARTITION BY cmm.cohort_month
        ORDER BY cmm.months_since_first
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS cumulative_revenue,

    -- Revenue per customer (this period)
    ROUND(cmm.cohort_revenue / NULLIF(cmm.active_customers, 0), 2)
        AS revenue_per_active_customer,

    -- Cumulative CLV (cumulative revenue / cohort size)
    ROUND(
        SUM(cmm.cohort_revenue) OVER (
            PARTITION BY cmm.cohort_month
            ORDER BY cmm.months_since_first
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) / cs.cohort_size, 2
    ) AS cumulative_clv_per_customer

FROM cohort_monthly_metrics cmm
JOIN cohort_sizes cs ON cmm.cohort_month = cs.cohort_month
WHERE cmm.months_since_first BETWEEN 0 AND 12
  AND cs.cohort_size >= 50  -- Exclude tiny cohorts for statistical reliability
ORDER BY cmm.cohort_month, cmm.months_since_first;

-- ============================================================================
-- INTERPRETATION:
--   - cumulative_clv_per_customer at month 6 and month 12 are the key metrics
--   - If CLV curve flattens early (month 2-3), most value is captured at
--     acquisition — retention programs have limited upside
--   - If CLV curve keeps climbing, retention investment has compounding ROI
--   - Compare cohort CLV across time: are newer cohorts more or less valuable?
--     Declining CLV by cohort = warning sign (market saturation, lower quality)
--   - This output feeds directly into a CLV curve chart in Power BI/Tableau
-- ============================================================================
