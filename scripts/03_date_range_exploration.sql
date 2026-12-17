-- Observed dates and age in completed years on the RFM reference date.
SELECT MIN(order_date) AS first_order_date,
       MAX(order_date) AS last_order_date,
       DATEDIFF(month, MIN(order_date), MAX(order_date)) AS order_range_months
FROM gold.fact_sales
WHERE order_date IS NOT NULL;

WITH snapshot_date AS (
    SELECT DATEADD(day, 1, MAX(order_date)) AS as_of_date
    FROM gold.fact_sales WHERE order_date IS NOT NULL
), ages AS (
    SELECT c.birthdate, s.as_of_date,
           DATEDIFF(year, c.birthdate, s.as_of_date)
             - CASE WHEN DATEADD(year, DATEDIFF(year, c.birthdate, s.as_of_date),
                                 c.birthdate) > s.as_of_date THEN 1 ELSE 0 END AS age
    FROM gold.dim_customers AS c
    CROSS JOIN snapshot_date AS s
    WHERE c.birthdate <= s.as_of_date
)
SELECT as_of_date, MIN(birthdate) AS oldest_birthdate, MAX(age) AS oldest_age,
       MAX(birthdate) AS youngest_birthdate, MIN(age) AS youngest_age
FROM ages
GROUP BY as_of_date;
