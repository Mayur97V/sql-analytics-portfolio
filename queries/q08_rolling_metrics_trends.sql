-- ============================================================================
-- Q8: ROLLING REVENUE & MOVING AVERAGE TRENDS
-- ============================================================================
-- BUSINESS QUESTION:
--   What does daily revenue look like smoothed by 7-day and 30-day moving
--   averages? Where are the anomalies and trend shifts?
--
-- WHY IT MATTERS:
--   Raw daily revenue is noisy. Moving averages reveal the true trend
--   underneath. The gap between the 7-day and 30-day MA signals momentum:
--   if the 7-day crosses above the 30-day, the business is accelerating.
--   Anomaly detection flags days that need investigation (promotions,
--   outages, data issues).
--
-- TECHNIQUES: Window functions (ROWS BETWEEN), running totals, STDDEV
-- ============================================================================

WITH daily_revenue AS (
    SELECT
        o.order_purchase_timestamp::DATE AS order_date,
        COUNT(DISTINCT o.order_id) AS orders,
        COUNT(DISTINCT c.customer_unique_id) AS unique_customers,
        ROUND(SUM(oi.price + oi.freight_value), 2) AS revenue,
        ROUND(SUM(oi.price), 2) AS product_revenue,
        ROUND(AVG(oi.price + oi.freight_value), 2) AS avg_item_value
    FROM orders o
    JOIN customers c ON o.customer_id = c.customer_id
    JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY 1
),

with_moving_avgs AS (
    SELECT
        order_date,
        orders,
        unique_customers,
        revenue,

        -- 7-day moving average
        ROUND(AVG(revenue) OVER (
            ORDER BY order_date
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ), 2) AS ma_7day,

        -- 30-day moving average
        ROUND(AVG(revenue) OVER (
            ORDER BY order_date
            ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
        ), 2) AS ma_30day,

        -- Running cumulative revenue (YTD-style)
        SUM(revenue) OVER (
            ORDER BY order_date
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS cumulative_revenue,

        -- 30-day rolling standard deviation (for anomaly detection)
        ROUND(STDDEV(revenue) OVER (
            ORDER BY order_date
            ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
        ), 2) AS stddev_30day,

        -- Day-over-day change
        revenue - LAG(revenue) OVER (ORDER BY order_date) AS dod_change,

        -- Day of week (for seasonal patterns)
        EXTRACT(DOW FROM order_date) AS day_of_week

    FROM daily_revenue
)

SELECT
    order_date,
    orders,
    unique_customers,
    revenue,
    ma_7day,
    ma_30day,
    cumulative_revenue,
    dod_change,

    -- Momentum indicator: 7-day MA vs 30-day MA
    ROUND(ma_7day - ma_30day, 2) AS momentum,
    CASE
        WHEN ma_7day > ma_30day THEN 'Accelerating'
        WHEN ma_7day < ma_30day THEN 'Decelerating'
        ELSE 'Neutral'
    END AS trend_signal,

    -- Anomaly flag: revenue > 2 standard deviations from 30-day mean
    CASE
        WHEN ABS(revenue - ma_30day) > 2 * NULLIF(stddev_30day, 0)
            THEN 'ANOMALY'
        WHEN ABS(revenue - ma_30day) > 1.5 * NULLIF(stddev_30day, 0)
            THEN 'WATCH'
        ELSE 'Normal'
    END AS anomaly_flag,

    -- Weekend flag
    CASE
        WHEN day_of_week IN (0, 6) THEN 'Weekend'
        ELSE 'Weekday'
    END AS day_type

FROM with_moving_avgs
WHERE order_date >= '2017-01-01'  -- Exclude sparse early data
ORDER BY order_date;

-- ============================================================================
-- INTERPRETATION:
--   - Momentum > 0 sustained for 7+ days = genuine growth trend
--   - Momentum < 0 after a spike = reversion from promotion (expected)
--   - ANOMALY flags need investigation: was there a sale, outage, or data error?
--   - Consistent weekend dips = expected seasonality, don't panic
--   - If 7-day MA crosses above 30-day MA ("golden cross"), that's a
--     strong positive signal for business trajectory
--   - This output maps directly to a time-series chart with dual-axis
--     (revenue bars + MA lines) in Power BI or Tableau
-- ============================================================================
