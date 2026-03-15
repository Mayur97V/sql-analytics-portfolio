-- ============================================================================
-- Q6: ORDER FUNNEL CONVERSION ANALYSIS
-- ============================================================================
-- BUSINESS QUESTION:
--   Where are orders dropping off in the fulfillment pipeline?
--   How long does each stage take, and where are the bottlenecks?
--
-- WHY IT MATTERS:
--   Order fulfillment speed directly impacts customer satisfaction and
--   repeat purchase probability. Identifying which stage has the highest
--   drop-off or longest duration tells operations exactly where to invest.
--
-- TECHNIQUES: Funnel stages, date diffs, conditional aggregation, conversion rates
-- ============================================================================

-- Part A: Funnel stage conversion rates
WITH order_stages AS (
    SELECT
        order_id,
        order_status,
        order_purchase_timestamp,
        order_approved_at,
        order_delivered_carrier_date,
        order_delivered_customer_date,
        order_estimated_delivery_date,

        -- Stage flags
        1 AS placed,
        CASE WHEN order_approved_at IS NOT NULL THEN 1 ELSE 0 END AS approved,
        CASE WHEN order_delivered_carrier_date IS NOT NULL THEN 1 ELSE 0 END AS shipped,
        CASE WHEN order_delivered_customer_date IS NOT NULL THEN 1 ELSE 0 END AS delivered,
        CASE WHEN order_status = 'canceled' THEN 1 ELSE 0 END AS canceled
    FROM orders
)

SELECT
    COUNT(*) AS total_orders_placed,
    SUM(approved) AS total_approved,
    SUM(shipped) AS total_shipped,
    SUM(delivered) AS total_delivered,
    SUM(canceled) AS total_canceled,

    -- Conversion rates between stages
    ROUND(SUM(approved) * 100.0 / COUNT(*), 2) AS placed_to_approved_pct,
    ROUND(SUM(shipped) * 100.0 / NULLIF(SUM(approved), 0), 2) AS approved_to_shipped_pct,
    ROUND(SUM(delivered) * 100.0 / NULLIF(SUM(shipped), 0), 2) AS shipped_to_delivered_pct,

    -- End-to-end conversion
    ROUND(SUM(delivered) * 100.0 / COUNT(*), 2) AS placed_to_delivered_pct,

    -- Cancellation rate
    ROUND(SUM(canceled) * 100.0 / COUNT(*), 2) AS cancellation_rate_pct
FROM order_stages;


-- Part B: Stage duration analysis (in hours)
WITH stage_durations AS (
    SELECT
        order_id,
        order_status,

        -- Hours between stages
        EXTRACT(EPOCH FROM (order_approved_at - order_purchase_timestamp)) / 3600.0
            AS hours_to_approve,
        EXTRACT(EPOCH FROM (order_delivered_carrier_date - order_approved_at)) / 3600.0
            AS hours_to_ship,
        EXTRACT(EPOCH FROM (order_delivered_customer_date - order_delivered_carrier_date)) / 3600.0
            AS hours_in_transit,
        EXTRACT(EPOCH FROM (order_delivered_customer_date - order_purchase_timestamp)) / 3600.0
            AS hours_total,

        -- Was it late?
        CASE
            WHEN order_delivered_customer_date > order_estimated_delivery_date THEN 1
            ELSE 0
        END AS is_late

    FROM orders
    WHERE order_status = 'delivered'
      AND order_approved_at IS NOT NULL
      AND order_delivered_carrier_date IS NOT NULL
      AND order_delivered_customer_date IS NOT NULL
)

SELECT
    COUNT(*) AS delivered_orders,

    -- Approval stage
    ROUND(AVG(hours_to_approve), 1) AS avg_hours_to_approve,
    ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY hours_to_approve), 1)
        AS median_hours_to_approve,

    -- Shipping preparation stage
    ROUND(AVG(hours_to_ship), 1) AS avg_hours_to_ship,
    ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY hours_to_ship), 1)
        AS median_hours_to_ship,

    -- In-transit stage
    ROUND(AVG(hours_in_transit), 1) AS avg_hours_in_transit,
    ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY hours_in_transit), 1)
        AS median_hours_in_transit,

    -- Total fulfillment
    ROUND(AVG(hours_total), 1) AS avg_hours_total,
    ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY hours_total), 1)
        AS median_hours_total,
    ROUND(PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY hours_total), 1)
        AS p95_hours_total,

    -- Late delivery rate
    ROUND(SUM(is_late) * 100.0 / COUNT(*), 2) AS late_delivery_rate_pct

FROM stage_durations
WHERE hours_to_approve >= 0
  AND hours_to_ship >= 0
  AND hours_in_transit >= 0;

-- ============================================================================
-- INTERPRETATION:
--   Part A:
--   - Any stage below 95% conversion = investigate immediately
--   - High cancellation rate at approval stage = payment issues
--   - Drop-off between shipped and delivered = logistics/carrier problems
--
--   Part B:
--   - Large gap between avg and median = skewed by outliers (a few very slow)
--   - P95 shows worst-case experience — if P95 is 3x the median, you have
--     a tail problem, not an average problem
--   - Late delivery rate directly correlates with negative reviews (see Q9)
--   - Fastest improvement usually comes from fixing the approval stage
--     (often just payment processing or fraud check automation)
-- ============================================================================
