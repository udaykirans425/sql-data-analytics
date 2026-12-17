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

During the warehouse build, the source contained 60,398 sales rows, but `gold.fact_sales` returned 120,796. A full-row duplicate check found **zero** duplicates. The generated product keys differed, so the rows looked distinct even when they represented the same sale.

The downloadable backup contains the three Gold tables with the expected row counts. The duplicate load occurred in my separate warehouse, which also has a Silver layer.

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

The `gold.customer_retention_analysis` view groups customers by their first observed purchase month. A customer counts as retained in a given month if they purchased during that month, even if they skipped earlier months. The query fills in months with zero purchases and omits the latest month, January 2014, because the data ends partway through it. December 2010 starts on the 29th, so the first acquisition cohort covers only three days.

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

Use SQL Server 2022 or later and SQL Server Management Studio (SSMS). Scripts 07 and 08 use `DATETRUNC`.

1. Restore the [sample backup](datasets/DataWarehouseAnalytics.bak) under an unused database name. Choose separate data and log files on your server. I tested the restore in a separate database. All 10 core sales and date metrics matched my warehouse, and `DBCC CHECKDB` reported zero allocation or consistency errors.
2. Select the restored database in SSMS. Run [script 01](scripts/01_init_database.sql) with `@CsvFolder = NULL`. Expect three matches for 18,484 customers, 295 products and 60,398 sales rows. The optional CSV instructions in script 01 are a separate setup path for an empty database.
3. Check the database selector in each new query tab. Run the [scripts](scripts/) as complete files. Scripts 00 and 02–11 are optional explorations. Run 12–15 in order to create or update four views, then run 16 to check data quality. Script 16 requires both reports from 12 and 13.

| Scripts | Purpose |
|---|---|
| 00 | Inspect tables and columns |
| 01 | Check the restored data or set up a separate CSV database |
| 02–11 | Explore dimensions, trends, cumulative sales, rankings and contributions |
| 12–13 | Build the customer and product reports |
| 14–15 | Build RFM features and monthly retention cohorts |
| [16](scripts/16_data_quality_checks.sql) | Run 23 checks on keys, transaction values, relationships and report revenue |

### Report definitions

- Customer age and recency use the day after the latest dated sale. This keeps historical results stable when you rerun the reports.
- In both reports, `lifespan` counts month boundaries. Monthly averages divide sales by `lifespan + 1`, including the first and last calendar months and any gaps. The customer segment threshold still uses 12 month boundaries.
- Average selling price in the product report equals revenue divided by units sold. Script 04 also shows the unweighted mean of the price column.
- Monthly and yearly trends include partial periods. Year-over-year comparisons require an observation in the previous calendar year. The retention analysis has its own cutoff described above.

### Interpreting the quality checks

Script 16 defaults to `@RequireCompleteDates = 0` for reports limited to dated sales. The results below are the expected checks for the sample. A check requiring review still counts toward the 23 checks, so the pass rate is 95.65% in both modes.

| `@RequireCompleteDates` | Passed | Failed | Review | Behavior |
|---|---:|---:|---:|---|
| `0` for dated reports | 22 | 0 | 1 | Lists the 19 undated rows for review |
| `1` for complete dates | 22 | 1 | 0 | Raises SQL Server error 51000 after showing the results |

The flag changes the severity of missing dates only. Other critical failures still raise an error in either mode.

## Project background and license

I built the foundational SQL analyses by following Baraa Khatib Salkini's [Data With Baraa SQL analytics project](https://github.com/DataWithBaraa/sql-data-analytics-project). The sample backup comes from that project. I extended the project with RFM segmentation, monthly cohort analysis, automated quality checks and the investigation of duplicated sales documented above.

[Uday Kiran Sirigiri](https://github.com/udaykirans425) · [MIT License and attribution](LICENSE)
