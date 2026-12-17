# Dataset Setup

This directory contains the SQL Server database backup used to
support customer analytics, product reporting, RFM segmentation,
and cohort retention analysis.

## Available Dataset

| File | Description |
|------|-------------|
| DataWarehouseAnalytics.bak | SQL Server database backup for analytical workflows |

## Prerequisites

- Microsoft SQL Server 2022 or later
- SQL Server Management Studio (SSMS)

## Database Restoration

1. Download `DataWarehouseAnalytics.bak`.
2. Open SQL Server Management Studio.
3. Connect to your SQL Server instance.
4. Right-click **Databases** and select **Restore Database**.
5. Select **Device** and locate the downloaded backup file.
6. Specify an unused destination database name and verify the file paths.
7. Complete the restoration.

## Required Data Objects

The analytical scripts depend on the following Gold-layer objects.

| Object | Purpose |
|--------|---------|
| gold.dim_customers | Customer attributes |
| gold.dim_products | Product attributes |
| gold.fact_sales | Sales transactions |

## Running the Analysis

Select the restored database in SSMS and follow the execution
instructions in the [main project README](../README.md).

## Alternative Data Source

The analytical workflows can also be executed against a compatible
SQL data warehouse containing the required Gold-layer objects.
