-- Compare observed annual revenue by product. The first and last years
-- can be partial. A year with no sales records has no comparison value.
WITH yearly_sales AS (
    SELECT YEAR(f.order_date) AS order_year, f.product_key, p.product_name,
           SUM(CAST(f.sales_amount AS bigint)) AS current_sales
    FROM gold.fact_sales AS f
    LEFT JOIN gold.dim_products AS p ON p.product_key = f.product_key
    WHERE f.order_date IS NOT NULL
    GROUP BY YEAR(f.order_date), f.product_key, p.product_name
), comparisons AS (
    SELECT order_year, product_key, product_name, current_sales,
           AVG(CAST(current_sales AS decimal(20,4))) OVER (PARTITION BY product_key) AS avg_sales,
           CASE WHEN LAG(order_year) OVER (PARTITION BY product_key ORDER BY order_year) = order_year - 1
                THEN LAG(current_sales) OVER (PARTITION BY product_key ORDER BY order_year)
           END AS py_sales
    FROM yearly_sales
)
SELECT order_year, product_key, product_name, current_sales,
       CAST(avg_sales AS decimal(20,2)) AS avg_sales,
       CAST(current_sales - avg_sales AS decimal(20,2)) AS diff_avg,
       CASE WHEN current_sales > avg_sales THEN 'Above Avg'
            WHEN current_sales < avg_sales THEN 'Below Avg'
            ELSE 'Avg' END AS avg_change,
       py_sales, current_sales - py_sales AS diff_py,
       CASE WHEN py_sales IS NULL THEN 'No prior-year data'
            WHEN current_sales > py_sales THEN 'Increase'
            WHEN current_sales < py_sales THEN 'Decrease'
            ELSE 'No Change' END AS py_change
FROM comparisons
ORDER BY product_name, product_key, order_year;
