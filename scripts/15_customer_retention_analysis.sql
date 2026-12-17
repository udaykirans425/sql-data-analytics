/*
===============================================================================
Customer Retention and Cohort Analysis
===============================================================================
Purpose:
    Evaluate customer retention patterns across monthly acquisition cohorts.

Objectives:
    - Identify each customer's first observed purchase month.
    - Group customers into monthly acquisition cohorts.
    - Calculate monthly customer retention rates.
    - Analyze customer engagement over a 12-month period.
    - Support downstream customer lifecycle modeling.

Methodology:
    - Cohort Month: First observed purchase month.
    - Month Index: Months elapsed since the first purchase.
    - Retention Rate: Active customers divided by original cohort size.
    - Exclude the latest potentially incomplete observation month.
===============================================================================
*/

-- =============================================================================
-- Create View: gold.customer_retention_analysis
-- =============================================================================

CREATE OR ALTER VIEW gold.customer_retention_analysis AS

WITH customer_activity AS (
    -- 1. Identify distinct monthly customer activity
    SELECT DISTINCT
        customer_key,
        DATEFROMPARTS(
            YEAR(order_date),
            MONTH(order_date),
            1
        ) AS purchase_month
    FROM gold.fact_sales
    WHERE customer_key IS NOT NULL
        AND order_number IS NOT NULL
        AND order_date IS NOT NULL
),

observation_period AS (
    -- 2. Establish the last complete observation month
    SELECT
        DATEADD(
            MONTH, -1, MAX(purchase_month)
        ) AS last_complete_month
    FROM customer_activity
),

customer_cohorts AS (
    -- 3. Assign customers to acquisition cohorts
    SELECT
        customer_key,
        purchase_month,
        MIN(purchase_month) OVER (
            PARTITION BY customer_key
        ) AS cohort_month
    FROM customer_activity
),

cohort_activity AS (
    -- 4. Calculate months since acquisition
    SELECT
        customer_key,
        cohort_month,
        purchase_month,
        DATEDIFF(
            MONTH,
            cohort_month,
            purchase_month
        ) AS month_index
    FROM customer_cohorts
),

cohort_sizes AS (
    -- 5. Calculate original cohort size
    SELECT
        cohort_month,
        COUNT(*) AS cohort_size
    FROM cohort_activity
    WHERE month_index = 0
    GROUP BY cohort_month
),

monthly_retention AS (
    -- 6. Calculate active customers per cohort
    SELECT
        cohort_month,
        month_index,
        COUNT(*) AS active_customers
    FROM cohort_activity
    WHERE month_index BETWEEN 0 AND 12
    GROUP BY
        cohort_month,
        month_index
),

month_series AS (
    -- 7. Generate monthly observation intervals
    SELECT month_index
    FROM (
        VALUES
            (0), (1), (2), (3), (4),
            (5), (6), (7), (8), (9),
            (10), (11), (12)
    ) AS months(month_index)
),

cohort_calendar AS (
    -- 8. Include observable months with zero activity
    SELECT
        c.cohort_month,
        c.cohort_size,
        m.month_index,
        DATEADD(
            MONTH,
            m.month_index,
            c.cohort_month
        ) AS activity_month
    FROM cohort_sizes c
    CROSS JOIN month_series m
    CROSS JOIN observation_period o
    WHERE DATEADD(
        MONTH,
        m.month_index,
        c.cohort_month
    ) <= o.last_complete_month
)

-- =============================================================================
-- 9. Calculate Monthly Retention Metrics
-- =============================================================================

SELECT
    c.cohort_month,
    c.activity_month,
    c.month_index,
    c.cohort_size,
    COALESCE(r.active_customers, 0) AS active_customers,

    c.cohort_size - COALESCE(r.active_customers, 0)
        AS inactive_customers,

    CAST(
        100.0 * COALESCE(r.active_customers, 0)
        / NULLIF(c.cohort_size, 0)
        AS DECIMAL(6,2)
    ) AS retention_rate_pct

FROM cohort_calendar c
LEFT JOIN monthly_retention r
    ON c.cohort_month = r.cohort_month
    AND c.month_index = r.month_index;
GO

-- =============================================================================
-- 10. Monthly Retention Summary
-- =============================================================================

SELECT
    month_index,
    COUNT(*) AS total_cohorts,
    SUM(cohort_size) AS total_customers,
    SUM(active_customers) AS retained_customers,

    CAST(
        100.0 * SUM(active_customers)
        / NULLIF(SUM(cohort_size), 0)
        AS DECIMAL(6,2)
    ) AS weighted_retention_rate_pct

FROM gold.customer_retention_analysis
GROUP BY month_index
ORDER BY month_index;
GO
