-- Customer report. Only dated purchases contribute to these metrics.
-- Lifespan counts month boundaries. Monthly spend includes both endpoint months.
CREATE OR ALTER VIEW gold.report_customers AS
WITH purchases AS (
    SELECT customer_key, COUNT(DISTINCT order_number) AS total_orders,
           SUM(CAST(sales_amount AS bigint)) AS total_sales,
           SUM(CAST(quantity AS bigint)) AS total_quantity,
           COUNT(DISTINCT product_key) AS total_products,
           MAX(order_date) AS last_order_date,
           DATEDIFF(month, MIN(order_date), MAX(order_date)) AS lifespan
    FROM gold.fact_sales
    WHERE order_date IS NOT NULL
    GROUP BY customer_key
), snapshot_date AS (
    SELECT *, DATEADD(day, 1, MAX(last_order_date) OVER ()) AS as_of_date
    FROM purchases
), details AS (
    SELECT s.*, c.customer_number, CONCAT(c.first_name, ' ', c.last_name) AS customer_name,
           CASE WHEN c.birthdate <= s.as_of_date THEN
               DATEDIFF(year, c.birthdate, s.as_of_date) -
               CASE WHEN DATEADD(year, DATEDIFF(year, c.birthdate, s.as_of_date),
                                 c.birthdate) > s.as_of_date THEN 1 ELSE 0 END
           END AS age
    FROM snapshot_date AS s
    LEFT JOIN gold.dim_customers AS c ON c.customer_key = s.customer_key
)
SELECT customer_key, customer_number, customer_name, age,
       CASE WHEN age IS NULL THEN 'Unknown'
            WHEN age < 20 THEN 'Under 20'
            WHEN age < 30 THEN '20-29'
            WHEN age < 40 THEN '30-39'
            WHEN age < 50 THEN '40-49'
            ELSE '50 and above' END AS age_group,
       CASE WHEN lifespan >= 12 AND total_sales > 5000 THEN 'VIP'
            WHEN lifespan >= 12 THEN 'Regular'
            ELSE 'New' END AS customer_segment,
       last_order_date, DATEDIFF(month, last_order_date, as_of_date) AS recency,
       total_orders, total_sales, total_quantity, total_products, lifespan,
       CAST(1.0 * total_sales / NULLIF(total_orders, 0) AS decimal(19,2)) AS avg_order_value,
       CAST(1.0 * total_sales / (lifespan + 1) AS decimal(19,2)) AS avg_monthly_spend,
       as_of_date
FROM details;
GO
