# Sample Outputs & Expected Results

This document describes the expected output structure for each query. Actual values depend on the Olist dataset version.

---

## Q1 — Executive Revenue KPI Dashboard

| month | total_orders | unique_customers | total_revenue | avg_order_value | revenue_growth_pct |
|-------|-------------|-----------------|---------------|-----------------|-------------------|
| 2017-01-01 | 687 | 678 | 98,472.35 | 143.33 | NULL |
| 2017-02-01 | 1,462 | 1,441 | 212,356.18 | 145.25 | 115.6 |
| ... | ... | ... | ... | ... | ... |

**Key insight:** Revenue growth is strongest in mid-2017 through early 2018, with MoM growth stabilizing around 5-15% as the marketplace matures.

---

## Q2 — Monthly Customer Cohort Retention

| cohort_month | cohort_size | months_since_acquisition | retention_pct |
|-------------|-------------|------------------------|---------------|
| 2017-01-01 | 678 | 0 | 100.00 |
| 2017-01-01 | 678 | 1 | 1.47 |
| 2017-01-01 | 678 | 2 | 0.88 |

**Key insight:** Retention in this dataset is very low (~1-3% at month 1), which is common for marketplace models where customers don't create strong platform loyalty. This is the baseline against which any retention initiative would be measured.

---

## Q5 — RFM Customer Segmentation

| segment | customer_count | pct_of_total | avg_monetary | revenue_share_pct |
|---------|---------------|-------------|-------------|-------------------|
| Champions | ~2,500 | ~2.6% | ~450.00 | ~8.5% |
| Lost | ~25,000 | ~26% | ~120.00 | ~22% |
| New Customers | ~15,000 | ~16% | ~160.00 | ~18% |

**Key insight:** "Lost" customers represent the largest segment by count, which aligns with the low retention rates in Q2. The "Champions" segment, while small, generates disproportionate revenue per customer.

---

## Q9 — Seller Performance Scorecard

| performance_tier | seller_count | avg_composite_score |
|-----------------|-------------|-------------------|
| Platinum | ~50 | 4.2+ |
| Gold | ~150 | 3.0-3.9 |
| Silver | ~200 | 2.0-2.9 |
| At Risk | ~100 | <2.0 |

**Key insight:** Look for sellers flagged as "HIGH RISK" — these are high-revenue sellers with poor quality scores. They generate significant revenue but may be driving customer churn through late deliveries or poor products.

---

## Q10 — Data Quality Audit

Expected findings on the Olist dataset:

- **Null rates:** `order_delivered_customer_date` will show ~3-4% nulls (orders not yet delivered or canceled)
- **Orphan records:** Expected to be 0 across all relationships (dataset is well-maintained)
- **Logical issues:** Small number of "delivered before shipped" records (~0.01%) likely due to timezone handling
- **Payment mismatch:** ~8-12% of orders show discrepancy > $1 between item total and payment total (vouchers, installment rounding)

---

## How to Generate Actual Outputs

```bash
# Using DuckDB
duckdb olist.db < queries/q01_revenue_kpi_dashboard.sql > results/q01_output.csv

# Using PostgreSQL
psql -d olist_analytics -f queries/q01_revenue_kpi_dashboard.sql > results/q01_output.csv
```
