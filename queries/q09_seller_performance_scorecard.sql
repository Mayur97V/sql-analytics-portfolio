-- ============================================================================
-- Q9: SELLER PERFORMANCE SCORECARD
-- ============================================================================
-- BUSINESS QUESTION:
--   Which sellers are top performers across revenue, delivery speed, and
--   customer satisfaction? Which sellers are a risk to the platform?
--
-- WHY IT MATTERS:
--   Marketplace platforms live and die by seller quality. A seller with
--   high revenue but terrible reviews is a churn risk (for their customers).
--   A seller with great reviews but slow shipping is leaving money on the
--   table. This scorecard gives marketplace ops a single view to manage
--   seller performance.
--
-- TECHNIQUES: Multi-metric scoring, NTILE ranking, composite scores, CASE
-- ============================================================================

WITH seller_metrics AS (
    SELECT
        oi.seller_id,
        s.seller_city,
        s.seller_state,

        -- Revenue metrics
        COUNT(DISTINCT o.order_id) AS total_orders,
        COUNT(DISTINCT oi.order_item_id) AS total_items_sold,
        ROUND(SUM(oi.price), 2) AS total_revenue,
        ROUND(AVG(oi.price), 2) AS avg_item_price,
        COUNT(DISTINCT
            EXTRACT(MONTH FROM o.order_purchase_timestamp)::TEXT
            || '-' || EXTRACT(YEAR FROM o.order_purchase_timestamp)::TEXT
        ) AS active_months,

        -- Delivery speed (avg days from carrier pickup to customer delivery)
        ROUND(AVG(
            EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_delivered_carrier_date))
            / 86400.0
        ), 1) AS avg_delivery_days,

        -- Late delivery rate
        ROUND(
            SUM(CASE
                WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date THEN 1
                ELSE 0
            END) * 100.0 / NULLIF(COUNT(*), 0), 2
        ) AS late_delivery_rate_pct,

        -- Customer satisfaction (average review score)
        ROUND(AVG(r.review_score), 2) AS avg_review_score,

        -- Negative review rate (1 or 2 stars)
        ROUND(
            SUM(CASE WHEN r.review_score <= 2 THEN 1 ELSE 0 END) * 100.0
            / NULLIF(COUNT(r.review_score), 0), 2
        ) AS negative_review_rate_pct

    FROM order_items oi
    JOIN orders o ON oi.order_id = o.order_id
    JOIN sellers s ON oi.seller_id = s.seller_id
    LEFT JOIN order_reviews r ON o.order_id = r.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
    GROUP BY 1, 2, 3
    HAVING COUNT(DISTINCT o.order_id) >= 10  -- Minimum orders for reliability
),

scored AS (
    SELECT
        *,
        -- Score each dimension 1-5 (5 = best)
        NTILE(5) OVER (ORDER BY total_revenue ASC) AS revenue_score,
        NTILE(5) OVER (ORDER BY avg_delivery_days DESC) AS speed_score,     -- Lower days = higher score
        NTILE(5) OVER (ORDER BY avg_review_score ASC) AS satisfaction_score,
        NTILE(5) OVER (ORDER BY late_delivery_rate_pct DESC) AS reliability_score  -- Lower late % = higher
    FROM seller_metrics
)

SELECT
    seller_id,
    seller_city,
    seller_state,
    total_orders,
    total_revenue,
    avg_item_price,
    active_months,
    avg_delivery_days,
    late_delivery_rate_pct,
    avg_review_score,
    negative_review_rate_pct,

    -- Individual scores
    revenue_score,
    speed_score,
    satisfaction_score,
    reliability_score,

    -- Weighted composite score (revenue 30%, speed 25%, satisfaction 25%, reliability 20%)
    ROUND(
        revenue_score * 0.30
        + speed_score * 0.25
        + satisfaction_score * 0.25
        + reliability_score * 0.20
    , 2) AS composite_score,

    -- Performance tier
    CASE
        WHEN (revenue_score * 0.30 + speed_score * 0.25
              + satisfaction_score * 0.25 + reliability_score * 0.20) >= 4.0
            THEN 'Platinum'
        WHEN (revenue_score * 0.30 + speed_score * 0.25
              + satisfaction_score * 0.25 + reliability_score * 0.20) >= 3.0
            THEN 'Gold'
        WHEN (revenue_score * 0.30 + speed_score * 0.25
              + satisfaction_score * 0.25 + reliability_score * 0.20) >= 2.0
            THEN 'Silver'
        ELSE 'At Risk'
    END AS performance_tier,

    -- Risk flag: high revenue but poor satisfaction or reliability
    CASE
        WHEN revenue_score >= 4 AND (satisfaction_score <= 2 OR reliability_score <= 2)
            THEN 'HIGH RISK - High Revenue, Poor Quality'
        WHEN revenue_score <= 2 AND satisfaction_score >= 4
            THEN 'OPPORTUNITY - Great Quality, Underperforming Revenue'
        ELSE NULL
    END AS action_flag

FROM scored
ORDER BY composite_score DESC;

-- ============================================================================
-- INTERPRETATION:
--   - "Platinum" sellers: Feature them, give them priority placement,
--     protect the relationship
--   - "At Risk" sellers: Remediation plan or potential deplatforming
--   - "HIGH RISK" flag: These sellers generate revenue but damage the brand.
--     Every bad delivery from a high-volume seller multiplies churn.
--   - "OPPORTUNITY" flag: Great sellers who need more visibility/traffic.
--     Easiest ROI in the marketplace.
--   - Adjust composite weights based on business priority
--     (e.g., if NPS is down, increase satisfaction_score weight)
-- ============================================================================
