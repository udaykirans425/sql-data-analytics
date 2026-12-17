-- Assign each catalog product to a single cost range.
WITH product_segments AS (
    SELECT CASE WHEN cost IS NULL THEN 'Unknown'
                WHEN cost < 100 THEN 'Below 100'
                WHEN cost < 500 THEN '100 to under 500'
                WHEN cost <= 1000 THEN '500 to 1000'
                ELSE 'Above 1000' END AS cost_range
    FROM gold.dim_products
)
SELECT cost_range, COUNT_BIG(*) AS total_products
FROM product_segments
GROUP BY cost_range
ORDER BY total_products DESC, cost_range;

-- Use the same dated population and month boundaries as report_customers.
WITH spending AS (
    SELECT customer_key, SUM(CAST(sales_amount AS bigint)) AS total_sales,
           DATEDIFF(month, MIN(order_date), MAX(order_date)) AS lifespan
    FROM gold.fact_sales
    WHERE order_date IS NOT NULL
    GROUP BY customer_key
), segmented AS (
    SELECT CASE WHEN lifespan >= 12 AND total_sales > 5000 THEN 'VIP'
                WHEN lifespan >= 12 THEN 'Regular'
                ELSE 'New' END AS customer_segment
    FROM spending
)
SELECT customer_segment, COUNT_BIG(*) AS total_customers
FROM segmented
GROUP BY customer_segment
ORDER BY total_customers DESC, customer_segment;
