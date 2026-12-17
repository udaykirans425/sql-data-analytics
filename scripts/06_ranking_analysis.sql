-- The first query selects exactly five products. The second retains all ties.
SELECT TOP (5) f.product_key, p.product_name, SUM(f.sales_amount) AS total_revenue
FROM gold.fact_sales AS f
LEFT JOIN gold.dim_products AS p ON p.product_key = f.product_key
GROUP BY f.product_key, p.product_name
ORDER BY total_revenue DESC, f.product_key;

WITH ranked_products AS (
    SELECT f.product_key, p.product_name, SUM(f.sales_amount) AS total_revenue,
           RANK() OVER (ORDER BY SUM(f.sales_amount) DESC) AS revenue_rank
    FROM gold.fact_sales AS f
    LEFT JOIN gold.dim_products AS p ON p.product_key = f.product_key
    GROUP BY f.product_key, p.product_name
)
SELECT product_key, product_name, total_revenue, revenue_rank
FROM ranked_products
WHERE revenue_rank <= 5
ORDER BY revenue_rank, product_key;

-- Lowest revenue among products sold.
SELECT TOP (5) f.product_key, p.product_name, SUM(f.sales_amount) AS total_revenue
FROM gold.fact_sales AS f
LEFT JOIN gold.dim_products AS p ON p.product_key = f.product_key
GROUP BY f.product_key, p.product_name
ORDER BY total_revenue, f.product_key;

-- Use customer keys for reproducible rankings without displaying customer names.
SELECT TOP (10) customer_key, SUM(sales_amount) AS total_revenue
FROM gold.fact_sales
GROUP BY customer_key
ORDER BY total_revenue DESC, customer_key;

SELECT TOP (3) customer_key, COUNT(DISTINCT order_number) AS total_orders
FROM gold.fact_sales
GROUP BY customer_key
ORDER BY total_orders, customer_key;
