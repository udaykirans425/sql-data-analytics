/*
===============================================================================
Automated Data Quality Checks
===============================================================================
Purpose:
    Validate data quality and consistency before downstream analytics,
    feature engineering, and machine learning workflows.

Objectives:
    - Detect missing values in critical fields.
    - Identify duplicate dimension keys.
    - Validate referential integrity.
    - Detect potentially invalid transaction values.
    - Generate standardized data quality assessment results.
    - Flag critical failures for automated pipeline integration.
===============================================================================
*/

SET NOCOUNT ON;

-- =============================================================================
-- 1. Initialize Data Quality Results
-- =============================================================================

IF OBJECT_ID('tempdb..#data_quality_results') IS NOT NULL
    DROP TABLE #data_quality_results;

CREATE TABLE #data_quality_results (
    check_id INT IDENTITY(1,1),
    table_name VARCHAR(100),
    check_description VARCHAR(200),
    severity VARCHAR(20),
    issue_count BIGINT,
    execution_time DATETIME2 DEFAULT SYSDATETIME()
);

-- =============================================================================
-- 2. Table Completeness Checks
-- =============================================================================

INSERT INTO #data_quality_results
    (table_name, check_description, severity, issue_count)

SELECT
    'gold.fact_sales',
    'Empty sales table',
    'Critical',
    CASE WHEN COUNT_BIG(*) = 0 THEN 1 ELSE 0 END
FROM gold.fact_sales

UNION ALL

SELECT
    'gold.dim_customers',
    'Empty customer dimension',
    'Critical',
    CASE WHEN COUNT_BIG(*) = 0 THEN 1 ELSE 0 END
FROM gold.dim_customers

UNION ALL

SELECT
    'gold.dim_products',
    'Empty product dimension',
    'Critical',
    CASE WHEN COUNT_BIG(*) = 0 THEN 1 ELSE 0 END
FROM gold.dim_products;

-- =============================================================================
-- 3. Missing Value Checks
-- =============================================================================

INSERT INTO #data_quality_results
    (table_name, check_description, severity, issue_count)

SELECT
    'gold.fact_sales',
    'Missing customer keys',
    'Critical',
    COUNT_BIG(*)
FROM gold.fact_sales
WHERE customer_key IS NULL

UNION ALL

SELECT
    'gold.fact_sales',
    'Missing product keys',
    'Critical',
    COUNT_BIG(*)
FROM gold.fact_sales
WHERE product_key IS NULL

UNION ALL

SELECT
    'gold.fact_sales',
    'Missing order numbers',
    'Critical',
    COUNT_BIG(*)
FROM gold.fact_sales
WHERE order_number IS NULL

UNION ALL

SELECT
    'gold.fact_sales',
    'Missing order dates',
    'Critical',
    COUNT_BIG(*)
FROM gold.fact_sales
WHERE order_date IS NULL

UNION ALL

SELECT
    'gold.fact_sales',
    'Missing sales amounts',
    'Critical',
    COUNT_BIG(*)
FROM gold.fact_sales
WHERE sales_amount IS NULL

UNION ALL

SELECT
    'gold.fact_sales',
    'Missing transaction quantities',
    'Critical',
    COUNT_BIG(*)
FROM gold.fact_sales
WHERE quantity IS NULL;

-- =============================================================================
-- 4. Dimension Key Validation
-- =============================================================================

INSERT INTO #data_quality_results
    (table_name, check_description, severity, issue_count)

SELECT
    'gold.dim_customers',
    'Duplicate customer keys',
    'Critical',
    COUNT_BIG(*)
FROM (
    SELECT customer_key
    FROM gold.dim_customers
    GROUP BY customer_key
    HAVING COUNT(*) > 1
) AS duplicate_customers

UNION ALL

SELECT
    'gold.dim_products',
    'Duplicate product keys',
    'Critical',
    COUNT_BIG(*)
FROM (
    SELECT product_key
    FROM gold.dim_products
    GROUP BY product_key
    HAVING COUNT(*) > 1
) AS duplicate_products;

-- =============================================================================
-- 5. Referential Integrity Checks
-- =============================================================================

INSERT INTO #data_quality_results
    (table_name, check_description, severity, issue_count)

SELECT
    'gold.fact_sales',
    'Unmatched customer references',
    'Critical',
    COUNT_BIG(*)
FROM gold.fact_sales f
WHERE f.customer_key IS NOT NULL
AND NOT EXISTS (
    SELECT 1
    FROM gold.dim_customers c
    WHERE c.customer_key = f.customer_key
)

UNION ALL

SELECT
    'gold.fact_sales',
    'Unmatched product references',
    'Critical',
    COUNT_BIG(*)
FROM gold.fact_sales f
WHERE f.product_key IS NOT NULL
AND NOT EXISTS (
    SELECT 1
    FROM gold.dim_products p
    WHERE p.product_key = f.product_key
);

-- =============================================================================
-- 6. Business Rule Validation
-- =============================================================================

INSERT INTO #data_quality_results
    (table_name, check_description, severity, issue_count)

SELECT
    'gold.fact_sales',
    'Negative sales amounts requiring review',
    'Warning',
    COUNT_BIG(*)
FROM gold.fact_sales
WHERE sales_amount < 0

UNION ALL

SELECT
    'gold.fact_sales',
    'Zero or negative quantities requiring review',
    'Warning',
    COUNT_BIG(*)
FROM gold.fact_sales
WHERE quantity <= 0

UNION ALL

SELECT
    'gold.fact_sales',
    'Future order dates requiring review',
    'Warning',
    COUNT_BIG(*)
FROM gold.fact_sales
WHERE CAST(order_date AS DATE) > CAST(GETDATE() AS DATE);

-- =============================================================================
-- 7. Detailed Data Quality Report
-- =============================================================================

SELECT
    check_id,
    table_name,
    check_description,
    severity,
    issue_count,

    CASE
        WHEN issue_count = 0 THEN 'PASS'
        WHEN severity = 'Critical' THEN 'FAIL'
        ELSE 'REVIEW'
    END AS validation_status,

    execution_time

FROM #data_quality_results
ORDER BY check_id;

-- =============================================================================
-- 8. Data Quality Summary
-- =============================================================================

SELECT
    COUNT(*) AS total_checks,

    SUM(
        CASE WHEN issue_count = 0
        THEN 1 ELSE 0 END
    ) AS passed_checks,

    SUM(
        CASE WHEN issue_count > 0
        AND severity = 'Critical'
        THEN 1 ELSE 0 END
    ) AS failed_checks,

    SUM(
        CASE WHEN issue_count > 0
        AND severity = 'Warning'
        THEN 1 ELSE 0 END
    ) AS checks_requiring_review,

    CAST(
        100.0 * SUM(
            CASE WHEN issue_count = 0
            THEN 1 ELSE 0 END
        ) / NULLIF(COUNT(*), 0)
        AS DECIMAL(5,2)
    ) AS check_pass_rate_pct

FROM #data_quality_results;

-- =============================================================================
-- 9. Raise an Error for Critical Data Quality Failures
-- =============================================================================

IF EXISTS (
    SELECT 1
    FROM #data_quality_results
    WHERE severity = 'Critical'
    AND issue_count > 0
)
BEGIN
    THROW 51000, 'Critical data quality checks failed.', 1;
END;

DROP TABLE #data_quality_results;
