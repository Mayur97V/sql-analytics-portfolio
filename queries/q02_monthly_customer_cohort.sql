-- ============================================================================
-- Q2: MONTHLY CUSTOMER COHORT RETENTION ANALYSIS
-- ============================================================================
-- BUSINESS QUESTION:
--   Of customers acquired in each month, what percentage return to purchase
--   in subsequent months? Which cohorts retain best?
--
-- WHY IT MATTERS:
--   Retention is the single most important metric for sustainable growth.
--   A 5% improvement in retention can increase profits by 25-95%.
--   This query builds the classic cohort retention matrix that every
--   product and finance team needs.
--
-- TECHNIQUES: Cohort assignment, self-join, conditional aggregation
-- ============================================================================

WITH customer_first_order AS (
    -- Assign each customer to their acquisition cohort (first purchase month)
    SELECT
        c.customer_unique_id,
        DATE_TRUNC('month', MIN(o.order_purchase_timestamp))::DATE AS cohort_month
    FROM orders o
    JOIN customers c ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
    GROUP BY 1
),

customer_activity AS (
    -- Get every month each customer was active
    SELECT DISTINCT
        c.customer_unique_id,
        DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS activity_month
    FROM orders o
    JOIN customers c ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
),

cohort_data AS (
    -- Join activity to cohort and calculate months since acquisition
    SELECT
        cfo.cohort_month,
        ca.activity_month,
        -- Months elapsed since cohort month
        (EXTRACT(YEAR FROM ca.activity_month) - EXTRACT(YEAR FROM cfo.cohort_month)) * 12
        + (EXTRACT(MONTH FROM ca.activity_month) - EXTRACT(MONTH FROM cfo.cohort_month))
            AS months_since_acquisition,
        COUNT(DISTINCT ca.customer_unique_id) AS active_customers
    FROM customer_first_order cfo
    JOIN customer_activity ca ON cfo.customer_unique_id = ca.customer_unique_id
    GROUP BY 1, 2
),

cohort_sizes AS (
    SELECT
        cohort_month,
        COUNT(DISTINCT customer_unique_id) AS cohort_size
    FROM customer_first_order
    GROUP BY 1
)

SELECT
    cd.cohort_month,
    cs.cohort_size,
    cd.months_since_acquisition,
    cd.active_customers,
    ROUND(cd.active_customers * 100.0 / cs.cohort_size, 2) AS retention_pct
FROM cohort_data cd
JOIN cohort_sizes cs ON cd.cohort_month = cs.cohort_month
WHERE cd.months_since_acquisition BETWEEN 0 AND 12
ORDER BY cd.cohort_month, cd.months_since_acquisition;

-- ============================================================================
-- INTERPRETATION:
--   - Month 0 = 100% by definition (acquisition month)
--   - Healthy e-commerce retention: 20-30% at month 1, 10-15% at month 3
--   - If retention drops sharply after month 1, investigate onboarding/first
--     experience quality
--   - Cohorts acquired during promotions often show lower long-term retention
--   - This output feeds directly into a cohort heatmap in Power BI / Tableau
-- ============================================================================
