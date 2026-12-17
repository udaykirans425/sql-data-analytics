-- Monthly sales and cumulative revenue per unit across all dated sales.
-- Partial months are included, as in script 07.
WITH monthly AS (
    SELECT DATETRUNC(month, order_date) AS order_month,
           SUM(CAST(sales_amount AS bigint)) AS total_sales,
           SUM(CAST(quantity AS bigint)) AS total_quantity
    FROM gold.fact_sales
    WHERE order_date IS NOT NULL
    GROUP BY DATETRUNC(month, order_date)
), running AS (
    SELECT order_month, total_sales, total_quantity,
           SUM(total_sales) OVER (ORDER BY order_month ROWS UNBOUNDED PRECEDING) AS running_total_sales,
           SUM(total_quantity) OVER (ORDER BY order_month ROWS UNBOUNDED PRECEDING) AS running_units
    FROM monthly
)
SELECT order_month, total_sales, total_quantity, running_total_sales,
       CAST(1.0 * running_total_sales / NULLIF(running_units, 0) AS decimal(19,2))
           AS cumulative_revenue_per_unit
FROM running
ORDER BY order_month;
