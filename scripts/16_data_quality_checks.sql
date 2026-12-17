/*
    Automated data quality checks | SQL Server
    Run the entire batch in the project database after scripts 12 and 13.
    Reads only Gold objects. Requires the current-product dimension and
    reports that include sales with a non-null order date.

    Strict mode (1) blocks the pipeline on any missing order date.
    For reports explicitly limited to dated sales, set the flag to 0
    to keep missing dates visible as a warning. An empty dated population
    always fails. Do not use the warning mode for tasks requiring every date.

    Issue counts measure rows, duplicate key groups or failed assertions.
    Pass percentage measures checks, not the percentage of clean sales.
*/
SET NOCOUNT ON;
DECLARE @RequireCompleteDates bit = 0;
DECLARE @CheckedAt datetime2(0) = SYSDATETIME();

DECLARE @Results TABLE (
    check_id int PRIMARY KEY,
    table_name varchar(100) NOT NULL,
    check_description varchar(150) NOT NULL,
    severity varchar(10) NOT NULL,
    issue_count bigint NOT NULL
);

-- 1. Sales completeness and business rules
DECLARE @DateSeverity varchar(10) =
    CASE WHEN @RequireCompleteDates = 1 THEN 'Critical' ELSE 'Warning' END;

INSERT INTO @Results (check_id, table_name, check_description, severity, issue_count)
SELECT 1, 'gold.fact_sales', 'Empty sales dataset', 'Critical',
       CASE WHEN COUNT_BIG(*) = 0 THEN 1 ELSE 0 END FROM gold.fact_sales
UNION ALL
SELECT 2, 'gold.dim_customers', 'Empty customer dimension', 'Critical',
       CASE WHEN COUNT_BIG(*) = 0 THEN 1 ELSE 0 END FROM gold.dim_customers
UNION ALL
SELECT 3, 'gold.dim_products', 'Empty product dimension', 'Critical',
       CASE WHEN COUNT_BIG(*) = 0 THEN 1 ELSE 0 END FROM gold.dim_products
UNION ALL
SELECT 4, 'gold.fact_sales', 'Missing customer keys', 'Critical', COUNT_BIG(*)
FROM gold.fact_sales WHERE customer_key IS NULL
UNION ALL
SELECT 5, 'gold.fact_sales', 'Missing product keys', 'Critical', COUNT_BIG(*)
FROM gold.fact_sales WHERE product_key IS NULL
UNION ALL
SELECT 6, 'gold.fact_sales', 'Missing or blank order numbers', 'Critical', COUNT_BIG(*)
FROM gold.fact_sales WHERE NULLIF(LTRIM(RTRIM(order_number)), '') IS NULL
UNION ALL
SELECT 7, 'gold.fact_sales', 'Missing order dates', @DateSeverity, COUNT_BIG(*)
FROM gold.fact_sales WHERE order_date IS NULL
UNION ALL
SELECT 8, 'gold.fact_sales', 'Missing sales amounts', 'Critical', COUNT_BIG(*)
FROM gold.fact_sales WHERE sales_amount IS NULL
UNION ALL
SELECT 9, 'gold.fact_sales', 'Missing transaction quantities', 'Critical', COUNT_BIG(*)
FROM gold.fact_sales WHERE quantity IS NULL
UNION ALL
SELECT 10, 'gold.fact_sales', 'Negative sales amounts', 'Warning', COUNT_BIG(*)
FROM gold.fact_sales WHERE sales_amount < 0
UNION ALL
SELECT 11, 'gold.fact_sales', 'Zero or negative quantities', 'Warning', COUNT_BIG(*)
FROM gold.fact_sales WHERE quantity <= 0
UNION ALL
SELECT 12, 'gold.fact_sales', 'Future order dates', 'Warning', COUNT_BIG(*)
FROM gold.fact_sales WHERE CAST(order_date AS date) > CAST(GETDATE() AS date);

-- 2. Check generated keys and the product number used to join sales.
-- A new ROW_NUMBER value for each row can conceal duplicate products.
INSERT INTO @Results (check_id, table_name, check_description, severity, issue_count)
SELECT 13, 'gold.dim_customers', 'Missing dimension customer keys', 'Critical', COUNT_BIG(*)
FROM gold.dim_customers WHERE customer_key IS NULL
UNION ALL
SELECT 14, 'gold.dim_products', 'Missing dimension product keys', 'Critical', COUNT_BIG(*)
FROM gold.dim_products WHERE product_key IS NULL
UNION ALL
SELECT 15, 'gold.dim_customers', 'Duplicate customer key groups', 'Critical', COUNT_BIG(*)
FROM (
    SELECT customer_key FROM gold.dim_customers
    WHERE customer_key IS NOT NULL
    GROUP BY customer_key HAVING COUNT_BIG(*) > 1
) AS duplicate_customers
UNION ALL
SELECT 16, 'gold.dim_products', 'Duplicate product key groups', 'Critical', COUNT_BIG(*)
FROM (
    SELECT product_key FROM gold.dim_products
    WHERE product_key IS NOT NULL
    GROUP BY product_key HAVING COUNT_BIG(*) > 1
) AS duplicate_products
UNION ALL
SELECT 17, 'gold.dim_products', 'Missing or blank product numbers', 'Critical', COUNT_BIG(*)
FROM gold.dim_products WHERE NULLIF(LTRIM(RTRIM(product_number)), '') IS NULL
UNION ALL
SELECT 18, 'gold.dim_products', 'Duplicate active product number groups', 'Critical', COUNT_BIG(*)
FROM (
    SELECT LTRIM(RTRIM(product_number)) AS normalized_number
    FROM gold.dim_products
    WHERE NULLIF(LTRIM(RTRIM(product_number)), '') IS NOT NULL
    GROUP BY LTRIM(RTRIM(product_number))
    HAVING COUNT_BIG(*) > 1
) AS repeated_numbers;

-- 3. Check non-null references separately from missing keys.
INSERT INTO @Results (check_id, table_name, check_description, severity, issue_count)
SELECT 19, 'gold.fact_sales', 'Unmatched customer references', 'Critical', COUNT_BIG(*)
FROM gold.fact_sales AS f
WHERE f.customer_key IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM gold.dim_customers AS c WHERE c.customer_key = f.customer_key
)
UNION ALL
SELECT 20, 'gold.fact_sales', 'Unmatched product references', 'Critical', COUNT_BIG(*)
FROM gold.fact_sales AS f
WHERE f.product_key IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM gold.dim_products AS p WHERE p.product_key = f.product_key
);

-- 4. Reconcile each report to the same dated sales population.
-- Null totals fail explicitly so empty reports cannot pass by accident.
DECLARE @DatedRows bigint, @UndatedRows bigint,
        @DatedSales decimal(38,2), @UndatedSales decimal(38,2),
        @CustomerSales decimal(38,2), @ProductSales decimal(38,2);

SELECT @DatedRows   = COUNT_BIG(order_date),
       @UndatedRows = COUNT_BIG(*) - COUNT_BIG(order_date),
       @DatedSales  = SUM(CASE WHEN order_date IS NOT NULL
                               THEN CAST(sales_amount AS decimal(28,2)) END),
       @UndatedSales = SUM(CASE WHEN order_date IS NULL
                                THEN CAST(sales_amount AS decimal(28,2)) ELSE 0 END)
FROM gold.fact_sales;

SELECT @CustomerSales = SUM(CAST(total_sales AS decimal(28,2))) FROM gold.report_customers;
SELECT @ProductSales = SUM(CAST(total_sales AS decimal(28,2))) FROM gold.report_products;

INSERT INTO @Results (check_id, table_name, check_description, severity, issue_count)
VALUES
    (21, 'gold.fact_sales', 'No dated sales', 'Critical',
        CASE WHEN @DatedRows > 0 THEN 0 ELSE 1 END),
    (22, 'gold.report_customers', 'Customer revenue differs from dated sales or is missing', 'Critical',
        CASE WHEN @CustomerSales = @DatedSales THEN 0 ELSE 1 END),
    (23, 'gold.report_products', 'Product revenue differs from dated sales or is missing', 'Critical',
        CASE WHEN @ProductSales = @DatedSales THEN 0 ELSE 1 END);

-- 5. Return all three result grids before raising any critical error.
SELECT check_id, table_name, check_description, severity, issue_count,
       CASE WHEN issue_count = 0 THEN 'PASS'
            WHEN severity = 'Critical' THEN 'FAIL' ELSE 'REVIEW' END AS validation_status,
       @CheckedAt AS execution_time
FROM @Results
ORDER BY check_id;

SELECT @DatedRows AS dated_rows, @UndatedRows AS undated_rows,
       @UndatedSales AS excluded_revenue, @DatedSales AS dated_revenue,
       @CustomerSales AS customer_report_revenue, @ProductSales AS product_report_revenue;

SELECT COUNT(*) AS total_checks,
       SUM(CASE WHEN issue_count = 0 THEN 1 ELSE 0 END) AS passed_checks,
       SUM(CASE WHEN issue_count > 0 AND severity = 'Critical' THEN 1 ELSE 0 END) AS failed_checks,
       SUM(CASE WHEN issue_count > 0 AND severity = 'Warning' THEN 1 ELSE 0 END) AS checks_requiring_review,
       CAST(100.0 * SUM(CASE WHEN issue_count = 0 THEN 1 ELSE 0 END)
            / NULLIF(COUNT(*), 0) AS decimal(5,2)) AS check_pass_rate_pct
FROM @Results;

-- A batch-scoped table variable needs no manual cleanup on failure.
IF EXISTS (SELECT 1 FROM @Results WHERE severity = 'Critical' AND issue_count > 0)
BEGIN
    THROW 51000, 'Critical data quality checks failed. Inspect the FAIL rows in the first result grid.', 1;
END;
