-- Product report. Only dated purchases contribute to these metrics.
-- Unit price is weighted by units sold. Monthly revenue includes both endpoint months.
CREATE OR ALTER VIEW gold.report_products AS
WITH sales AS (
    SELECT product_key,
           DATEDIFF(month, MIN(order_date), MAX(order_date)) AS lifespan,
           MAX(order_date) AS last_sale_date,
           COUNT(DISTINCT order_number) AS total_orders,
           COUNT(DISTINCT customer_key) AS total_customers,
           SUM(CAST(sales_amount AS bigint)) AS total_sales,
           SUM(CAST(quantity AS bigint)) AS total_quantity
    FROM gold.fact_sales
    WHERE order_date IS NOT NULL
    GROUP BY product_key
), snapshot_date AS (
    SELECT *, DATEADD(day, 1, MAX(last_sale_date) OVER ()) AS as_of_date
    FROM sales
)
SELECT s.product_key, p.product_name, p.category, p.subcategory, p.cost,
       s.last_sale_date,
       DATEDIFF(month, s.last_sale_date, s.as_of_date) AS recency_in_months,
       CASE WHEN s.total_sales > 50000 THEN 'High-Performer'
            WHEN s.total_sales >= 10000 THEN 'Mid-Range'
            ELSE 'Low-Performer' END AS product_segment,
       s.lifespan, s.total_orders, s.total_sales, s.total_quantity, s.total_customers,
       CAST(1.0 * s.total_sales / NULLIF(s.total_quantity, 0) AS decimal(19,2)) AS avg_selling_price,
       CAST(1.0 * s.total_sales / NULLIF(s.total_orders, 0) AS decimal(19,2)) AS avg_order_revenue,
       CAST(1.0 * s.total_sales / (s.lifespan + 1) AS decimal(19,2)) AS avg_monthly_revenue,
       s.as_of_date
FROM snapshot_date AS s
LEFT JOIN gold.dim_products AS p ON p.product_key = s.product_key;
GO
