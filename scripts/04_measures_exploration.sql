-- All sales, including rows without an order date. Orders may span multiple rows.
WITH totals AS (
    SELECT COUNT_BIG(*) AS sales_rows,
           SUM(CAST(sales_amount AS bigint)) AS revenue,
           COUNT(DISTINCT order_number) AS orders,
           COUNT(DISTINCT customer_key) AS customers,
           COUNT(DISTINCT product_key) AS products,
           SUM(CAST(quantity AS bigint)) AS units,
           AVG(CAST(price AS decimal(19,4))) AS mean_line_price
    FROM gold.fact_sales
)
SELECT t.sales_rows, t.revenue AS total_sales, t.orders AS total_orders,
       t.customers AS purchasing_customers, t.products AS products_sold,
       t.units AS total_quantity,
       CAST(1.0 * t.revenue / NULLIF(t.orders, 0) AS decimal(19,2)) AS avg_order_value,
       CAST(t.mean_line_price AS decimal(19,2)) AS avg_line_price,
       CAST(1.0 * t.revenue / NULLIF(t.units, 0) AS decimal(19,2)) AS revenue_per_unit,
       (SELECT COUNT_BIG(*) FROM gold.dim_products) AS catalog_products,
       (SELECT COUNT_BIG(*) FROM gold.dim_customers) AS registered_customers
FROM totals AS t;

-- Reconcile the scope of the two reports with the all-sales totals above.
SELECT CASE WHEN order_date IS NULL THEN 'Undated' ELSE 'Dated' END AS sales_scope,
       COUNT_BIG(*) AS sales_rows, COUNT(DISTINCT customer_key) AS customers,
       SUM(CAST(sales_amount AS bigint)) AS revenue
FROM gold.fact_sales
GROUP BY CASE WHEN order_date IS NULL THEN 'Undated' ELSE 'Dated' END
ORDER BY sales_scope;
