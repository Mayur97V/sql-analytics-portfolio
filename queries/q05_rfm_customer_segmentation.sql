-- ============================================================================
-- Q5: RFM CUSTOMER SEGMENTATION
-- ============================================================================
-- BUSINESS QUESTION:
--   How can we segment customers into actionable groups based on their
--   Recency (how recently they purchased), Frequency (how often), and
--   Monetary value (how much they spent)?
--
-- WHY IT MATTERS:
--   RFM is the gold standard for customer segmentation in retail/e-commerce.
--   It directly informs: who gets win-back campaigns (high-value churned),
--   who gets loyalty rewards (champions), and where marketing dollars
--   should be concentrated.
--
-- TECHNIQUES: NTILE window function, CASE segmentation, multi-CTE pipeline
-- ============================================================================

WITH rfm_raw AS (
    -- Calculate raw RFM metrics per customer
    SELECT
        c.customer_unique_id,
        -- Recency: days since last purchase (relative to max date in dataset)
        DATE_PART('day',
            (SELECT MAX(order_purchase_timestamp) FROM orders)
            - MAX(o.order_purchase_timestamp)
        )::INT AS recency_days,
        -- Frequency: number of distinct orders
        COUNT(DISTINCT o.order_id) AS frequency,
        -- Monetary: total revenue from this customer
        ROUND(SUM(oi.price + oi.freight_value), 2) AS monetary
    FROM orders o
    JOIN customers c ON o.customer_id = c.customer_id
    JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY 1
),

rfm_scored AS (
    -- Score each dimension 1-5 using NTILE
    -- Recency: lower days = more recent = higher score (reverse)
    -- Frequency & Monetary: higher = better = higher score
    SELECT
        customer_unique_id,
        recency_days,
        frequency,
        monetary,
        NTILE(5) OVER (ORDER BY recency_days DESC)  AS r_score,  -- 5 = most recent
        NTILE(5) OVER (ORDER BY frequency ASC)       AS f_score,  -- 5 = most frequent
        NTILE(5) OVER (ORDER BY monetary ASC)        AS m_score   -- 5 = highest spend
    FROM rfm_raw
),

rfm_segmented AS (
    SELECT
        *,
        -- Combined RFM score (string for pattern matching)
        r_score::TEXT || f_score::TEXT || m_score::TEXT AS rfm_combined,
        -- Average score for overall ranking
        ROUND((r_score + f_score + m_score) / 3.0, 2) AS rfm_avg,

        -- Business segment assignment
        CASE
            WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4
                THEN 'Champions'
            WHEN r_score >= 4 AND f_score >= 3 AND m_score >= 3
                THEN 'Loyal Customers'
            WHEN r_score >= 4 AND f_score <= 2
                THEN 'New Customers'
            WHEN r_score = 3 AND f_score >= 3
                THEN 'At Risk - Needs Attention'
            WHEN r_score <= 2 AND f_score >= 4 AND m_score >= 4
                THEN 'Cannot Lose Them'
            WHEN r_score <= 2 AND f_score >= 2 AND m_score >= 2
                THEN 'Hibernating'
            WHEN r_score <= 2 AND f_score <= 2 AND m_score <= 2
                THEN 'Lost'
            ELSE 'Potential Loyalists'
        END AS segment
    FROM rfm_scored
)

-- Final output: segment-level summary
SELECT
    segment,
    COUNT(*) AS customer_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS pct_of_total,
    ROUND(AVG(recency_days), 0) AS avg_recency_days,
    ROUND(AVG(frequency), 2) AS avg_frequency,
    ROUND(AVG(monetary), 2) AS avg_monetary,
    ROUND(SUM(monetary), 2) AS total_revenue,
    ROUND(SUM(monetary) * 100.0 / SUM(SUM(monetary)) OVER (), 2) AS revenue_share_pct
FROM rfm_segmented
GROUP BY segment
ORDER BY total_revenue DESC;

-- ============================================================================
-- INTERPRETATION:
--   - "Champions" (high R, F, M): Reward them. They're your best customers.
--     Don't discount — they'll buy anyway. Offer early access or exclusives.
--
--   - "Cannot Lose Them" (low R, high F & M): URGENT win-back needed.
--     These were your best customers and they've gone quiet. Personal outreach,
--     high-value incentives.
--
--   - "New Customers" (high R, low F): Nurture sequence. Second purchase is
--     the hardest to get — targeted onboarding campaigns.
--
--   - "Lost" (low everything): Minimal investment. Re-engage with a final
--     discount, then suppress from paid campaigns to save CAC.
--
--   - Revenue share by segment tells you where the money actually comes from
--     vs. where you're spending marketing budget.
-- ============================================================================
