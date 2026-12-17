# SQL Data Analytics | Customer Segmentation and Retention

I used SQL Server to trace a twofold sales overcount, segment 18,482 customers by purchasing behavior and measure repeat purchases across 37 monthly cohorts.

**[SQL scripts](scripts/) · [Data quality investigation](#why-the-sales-count-doubled) · [Run the analysis](#run-the-analysis)**

## Key findings

- **Revenue concentration.** The 3,384 customers classified as *At Risk* represented 18.31% of customers and accounted for 37.29% of historical revenue from dated sales. This segment is a candidate for a reactivation test. The label comes from purchasing behavior and does not predict churn.
- **Repeat purchases.** Among 5,455 customers with a full year of follow-up, 194 purchased in month 10, 405 in month 11 and 418 in month 12. The increase warrants a closer look at product mix and seasonality before choosing when to send reminders.
- **Reporting accuracy.** A second product load doubled the number of sales rows in the reporting layer. After correcting the duplicate load, I reconciled 60,398 sales rows to the source and matched both reports to the same dated revenue total.

## Sales and reporting scope

The figures below come from my local `DataWarehouse` database. Observed order dates run from **December 29, 2010 through January 28, 2014**. Revenue is in the source data's monetary units.

| Measure | All sales | Sales with an order date |
|---|---:|---:|
| Sales rows | 60,398 | 60,379 |
| Distinct customers | 18,484 | 18,482 |
| Revenue | 29,356,250 | 29,351,258 |

Across all sales, **27,659 distinct orders** covered **130 products** and **60,423 units**, with an average order value of **1,061.36**.

Nineteen sales rows lacked an order date. They accounted for 4,992 in revenue across 15 customers. Two of those customers had no dated purchases. I preserved the rows in the source and excluded them from time-based analysis. Both the customer and product reports reconciled to **29,351,258**.

## Why the sales count doubled

The source contained 60,398 sales rows, but `gold.fact_sales` returned 120,796. A full-row duplicate check found **zero** duplicates. The generated product keys differed, so the rows looked distinct even when they represented the same sale.

I traced the discrepancy to two batches of 397 matching product records in `silver.crm_prd_info`. The current-product view contained 590 rows for 295 product numbers. Each sale matched two product rows.

I compared both batches, backed up the table and tested the correction inside a transaction before removing the second batch. The correction preserved product history and restored one active row per product number. [Check 18](scripts/16_data_quality_checks.sql) now tests the business key used in the join.

```sql
-- A current product number should identify exactly one product.
SELECT product_number, COUNT_BIG(*) AS active_rows
FROM gold.dim_products
GROUP BY product_number
HAVING COUNT_BIG(*) > 1;
```

## Customer segmentation

The `gold.customer_rfm_segmentation` view calculates **recency** in days, **frequency** as distinct orders and **monetary value** as total sales per customer. The reference date is January 29, 2014, one day after the last observed purchase.

| Segment | Customers | Dated revenue |
|---|---:|---:|
| At Risk | 3,384 | 10,945,543 |
| Champions | 2,045 | 9,099,490 |
| Loyal Customers | 2,694 | 5,506,017 |
| New Customers | 4,106 | 2,229,990 |
| Needs Attention | 2,185 | 852,291 |
| Hibernating | 4,068 | 717,927 |
| **Total** | **18,482** | **29,351,258** |

**Why only six segments appeared.** Of the 18,482 customers, 11,617 placed one distinct order. `PERCENT_RANK()` gave tied customers equal scores, so frequency scores jumped from 1 to 4 to 5. Recent single-order customers matched the *New Customers* rule first, leaving *Potential Loyalists* empty.

## Monthly retention

The `gold.customer_retention_analysis` view groups customers by their first observed purchase month. A customer counts as retained in a given month if they purchased during that month, even if they skipped earlier months. The analysis includes months with zero purchases and excludes January 2014 because the data ends partway through it.

The summary covers **37 acquisition cohorts**. To compare months fairly, I held the population fixed at the **25 cohorts** with a complete 12-month follow-up.

| Months since first purchase | Active customers out of 5,455 | Monthly retention |
|---:|---:|---:|
| 0 | 5,455 | 100.00% |
| 1 | 9 | 0.16% |
| 6 | 115 | 2.11% |
| 10 | 194 | 3.56% |
| 11 | 405 | 7.42% |
| 12 | 418 | 7.66% |

The standard summary uses all eligible cohorts at each month. For example, month 1 includes 16,834 customers and reports 2.00%. Limiting that calculation to the same 5,455 customers observed through month 12 gives 0.16%.

<details>
<summary>Reproduce the fixed-cohort comparison in SQL Server</summary>

```sql
WITH full_year AS (
    SELECT cohort_month
    FROM gold.customer_retention_analysis
    GROUP BY cohort_month
    HAVING COUNT(DISTINCT month_index) = 13
       AND MIN(month_index) = 0 AND MAX(month_index) = 12
)
SELECT r.month_index,
       SUM(r.cohort_size) AS eligible_customers,
       SUM(r.active_customers) AS active_customers,
       CAST(100.0 * SUM(r.active_customers)
            / NULLIF(SUM(r.cohort_size), 0) AS decimal(6,2)) AS retention_pct
FROM gold.customer_retention_analysis AS r
JOIN full_year AS f ON f.cohort_month = r.cohort_month
GROUP BY r.month_index
ORDER BY r.month_index;
```

</details>

## Run the analysis

1. Open SQL Server Management Studio and select a separate project database. If starting from the [sample backup](datasets/DataWarehouseAnalytics.bak), restore it under an unused database name with separate data and log files. The backup was successfully restored and validated against the working database. All 10 core sales and date metrics matched, and database integrity checks returned zero allocation or consistency errors.
2. Confirm that `gold.fact_sales`, `gold.dim_customers` and `gold.dim_products` are present. Review any database names and file paths before executing setup scripts. Skip database initialization when using an already populated database.
3. Open the [scripts directory](scripts/) and run the relevant files in the order below. Scripts 12–15 create or replace reporting views.

| Scripts | Purpose |
|---|---|
| 00–01 | Inspect the database and review initialization options |
| 02–11 | Explore dimensions, trends, cumulative sales, rankings and contributions |
| 12–13 | Build the customer and product reports |
| 14–15 | Build RFM features and monthly retention cohorts |
| [16](scripts/16_data_quality_checks.sql) | Run 23 checks on keys, transaction values, relationships and report revenue |

### Interpreting the quality checks

The script returns detailed results, revenue totals and a summary. The following outcomes were observed on the same local data.

| `@RequireCompleteDates` | Passed | Failed | Review | Behavior |
|---|---:|---:|---:|---|
| `0` for dated reports | 22 | 0 | 1 | Lists the 19 undated rows for review |
| `1` for complete dates | 22 | 1 | 0 | Raises SQL Server error 51000 after showing the results |

The flag changes the severity of missing dates only. Other critical failures still raise an error in either mode.

## Project background and license

I built the foundational SQL analyses by following Baraa Khatib Salkini's *Data With Baraa* tutorials. I extended the project with RFM segmentation, monthly cohort analysis, automated quality checks and the investigation of duplicated sales documented above.

[Uday Kiran Sirigiri](https://github.com/udaykirans425) · [MIT License and attribution](LICENSE)
