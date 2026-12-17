# SQL Data Analytics

## Project Overview

An end-to-end SQL analytics project focused on exploring business data, identifying performance trends, analyzing customer behavior, and evaluating product performance using SQL Server.

The project demonstrates structured exploratory data analysis (EDA), advanced SQL analytics, data segmentation, and business reporting.

## Project Objectives

- Explore database structures, dimensions, and business metrics.
- Analyze historical trends and cumulative performance.
- Segment customers and products based on business metrics.
- Evaluate individual contributions to overall performance.
- Develop reusable SQL queries for customer and product reporting.

## Technology Stack

| Technology | Purpose |
|---|---|
| Microsoft SQL Server | Database management and analytical processing |
| T-SQL | Data exploration, transformation, and analysis |
| SQL Server Management Studio (SSMS) | Query execution and database administration |
| Git & GitHub | Version control and project documentation |

## Analytical Techniques

| Analysis | Description |
|---|---|
| Database Exploration | Examine database objects, tables, and available data |
| Dimension Exploration | Identify unique categories and attribute distributions |
| Date Range Analysis | Determine historical data coverage |
| Measures Exploration | Calculate and evaluate key business metrics |
| Magnitude Analysis | Compare metrics across business dimensions |
| Ranking Analysis | Identify top and bottom performers |
| Change Over Time | Analyze historical trends and performance patterns |
| Cumulative Analysis | Evaluate running totals and cumulative performance |
| Performance Analysis | Compare performance across different periods |
| Data Segmentation | Group customers and products into meaningful categories |
| Part-to-Whole Analysis | Measure individual contributions to overall performance |

## Business Reports

### Customer Report

- Customer segmentation
- Purchasing behavior analysis
- Customer-level performance metrics

[View Customer Report](scripts/12_report_customers.sql)

### Product Report

- Product performance analysis
- Product-level sales metrics
- Performance comparison across product categories

[View Product Report](scripts/13_report_products.sql)

## Advanced Analytics & Machine Learning Data Preparation

This project extends traditional SQL analytics with customer behavioral
feature engineering, cohort-based retention analysis, and automated
data quality validation.

### Customer RFM Segmentation

- Engineered Recency, Frequency, and Monetary (RFM) features from transactional data.
- Applied percentile-based scoring using SQL window functions.
- Classified customers into behavioral segments, including Champions, Loyal Customers, and At-Risk Customers.
- Prepared reusable customer-level features for downstream predictive modeling.

[View SQL Implementation](scripts/14_customer_rfm_segmentation.sql)

### Customer Retention & Cohort Analysis

- Constructed monthly customer acquisition cohorts.
- Calculated retention rates across a 12-month observation window.
- Incorporated zero-activity periods to improve retention reporting.
- Generated weighted retention metrics for customer lifecycle analysis.

[View SQL Implementation](scripts/15_customer_retention_analysis.sql)

### Automated Data Quality Validation

- Implemented automated validation checks for missing values, duplicate keys, and referential integrity.
- Established severity-based validation rules for critical failures and warnings.
- Generated standardized data quality reports and check pass rates.
- Introduced exception handling to flag critical failures for downstream pipeline integration.

[View SQL Implementation](scripts/16_data_quality_checks.sql)

## Repository Structure

    sql-data-analytics/
    ├── datasets/       # Database backup and supporting data
    ├── scripts/        # SQL exploration, analysis, and reporting scripts
    ├── LICENSE         # MIT License
    └── README.md       # Project documentation

## Getting Started

1. Install Microsoft SQL Server and SQL Server Management Studio (SSMS).
2. Clone or download this repository.
3. Restore the database backup provided in the datasets directory.
4. Review the database initialization script before execution.
5. Execute the analytical queries in the scripts directory.
6. Explore the customer and product reports.

## Skills Demonstrated

- Advanced SQL and T-SQL
- Common Table Expressions (CTEs) and Window Functions
- Exploratory Data Analysis (EDA)
- Customer Segmentation and RFM Analysis
- Feature Engineering for Machine Learning
- Customer Retention and Cohort Analysis
- Time-Series Analysis
- Automated Data Quality Validation
- Business Performance Analysis and Reporting

## Project Background

The foundational SQL analytics exercises were developed while following
[Data With Baraa's SQL Analytics Project](https://github.com/DataWithBaraa/sql-data-analytics-project).

Additional implementations include RFM feature engineering, customer
retention analysis, automated data quality validation, and reporting
calculation improvements.

## Maintainer

**Uday Kiran**  
AI/ML Engineer

[LinkedIn](https://www.linkedin.com/in/udaykirans425/) | [GitHub](https://github.com/udaykirans425)

## License

This project is licensed under the [MIT License](LICENSE).
