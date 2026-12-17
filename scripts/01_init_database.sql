/*
    SQL Server | Set up or check the analytics database

    Default: restore datasets/DataWarehouseAnalytics.bak in SSMS first.
    Select the restored database in the toolbar and run this whole file.
    With @CsvFolder = NULL the script reads the three Gold objects only.
    Use the same database for scripts 02-16.

    Optional CSV setup (SQL Server 2022+ on Windows):
    1. Create and select a new, empty database named DataWarehouseAnalytics_CSV.
    2. Download the three Gold CSVs from the original tutorial project:
       https://github.com/DataWithBaraa/sql-data-analytics-project
       See 01_datasets/csv-files in that repository.
    3. Set @CsvFolder to the local folder on the SQL Server host.
       SQL Server must be able to read the files. Use UTF-8 CSV files
       with one header row, columns in the order below and LF line endings.
    4. Run the entire batch. A failed import rolls back its tables and schema.
       Never commit your local path.

    The table definitions follow the Data With Baraa project. See LICENSE.
*/
SET NOCOUNT ON;

DECLARE @CsvFolder nvarchar(2048) = NULL;
DECLARE @Customers bigint, @Products bigint, @Sales bigint;

-- Defer name resolution until after an optional import. This works with
-- both the tables in the backup and compatible views in the warehouse.
DECLARE @ReadCounts nvarchar(max) = N'
    SELECT @c = COUNT_BIG(*) FROM gold.dim_customers;
    SELECT @p = COUNT_BIG(*) FROM gold.dim_products;
    SELECT @s = COUNT_BIG(*) FROM gold.fact_sales;';

IF DB_ID() <= 4
    THROW 51001, 'Select the restored analytics database or the empty CSV database in SSMS.', 1;

IF @CsvFolder IS NULL
BEGIN
    IF OBJECT_ID(N'gold.dim_customers') IS NULL
       OR OBJECT_ID(N'gold.dim_products') IS NULL
       OR OBJECT_ID(N'gold.fact_sales') IS NULL
        THROW 51002, 'Missing Gold objects. Select the database restored from the sample backup.', 1;

    EXEC sys.sp_executesql @ReadCounts,
        N'@c bigint OUTPUT, @p bigint OUTPUT, @s bigint OUTPUT',
        @Customers OUTPUT, @Products OUTPUT, @Sales OUTPUT;

    IF @Customers = 0 OR @Products = 0 OR @Sales = 0
        THROW 51003, 'At least one Gold object is empty. Check the selected database.', 1;
END
ELSE
BEGIN
    -- An explicit folder alone cannot initiate a load into an existing project.
    IF DB_NAME() <> N'DataWarehouseAnalytics_CSV'
        THROW 51004, 'CSV setup requires a separate database named DataWarehouseAnalytics_CSV.', 1;

    IF @@TRANCOUNT <> 0 OR (@@OPTIONS & 2) <> 0
        THROW 51005, 'Use a new query session with implicit transactions off.', 1;

    IF SCHEMA_ID(N'gold') IS NOT NULL
       OR EXISTS (SELECT 1 FROM sys.objects WHERE is_ms_shipped = 0)
        THROW 51006, 'CSV setup requires an empty database without a gold schema.', 1;

    SET @CsvFolder = LTRIM(RTRIM(@CsvFolder));
    IF @CsvFolder NOT LIKE N'[A-Za-z]:\%'
        THROW 51007, 'Supply a local drive path for the CSV directory.', 1;

    IF RIGHT(@CsvFolder, 1) <> N'\'
        SET @CsvFolder += N'\';

    -- BULK INSERT expects a file literal. Escape quotes in the folder name.
    DECLARE @Folder nvarchar(max) = REPLACE(CAST(@CsvFolder AS nvarchar(max)), N'''', N'''''');
    DECLARE @Options nvarchar(300) = N'
        WITH (FORMAT = ''CSV'', CODEPAGE = ''65001'', FIRSTROW = 2,
              ROWTERMINATOR = ''0x0a'', MAXERRORS = 0);';

    DECLARE @Load nvarchar(max) =
        N'BULK INSERT gold.dim_customers FROM N''' + @Folder + N'gold.dim_customers.csv''' + @Options
      + N'BULK INSERT gold.dim_products FROM N'''  + @Folder + N'gold.dim_products.csv'''  + @Options
      + N'BULK INSERT gold.fact_sales FROM N'''    + @Folder + N'gold.fact_sales.csv'''    + @Options;

    BEGIN TRY
        BEGIN TRANSACTION;
        EXEC (N'CREATE SCHEMA gold AUTHORIZATION dbo;');

        EXEC (N'
            CREATE TABLE gold.dim_customers (
                customer_key int,
                customer_id int,
                customer_number nvarchar(50),
                first_name nvarchar(50),
                last_name nvarchar(50),
                country nvarchar(50),
                marital_status nvarchar(50),
                gender nvarchar(50),
                birthdate date,
                create_date date
            );

            CREATE TABLE gold.dim_products (
                product_key int,
                product_id int,
                product_number nvarchar(50),
                product_name nvarchar(50),
                category_id nvarchar(50),
                category nvarchar(50),
                subcategory nvarchar(50),
                maintenance nvarchar(50),
                cost int,
                product_line nvarchar(50),
                start_date date
            );

            CREATE TABLE gold.fact_sales (
                order_number nvarchar(50),
                product_key int,
                customer_key int,
                order_date date,
                shipping_date date,
                due_date date,
                sales_amount int,
                quantity tinyint,
                price int
            );');

        EXEC sys.sp_executesql @Load;
        EXEC sys.sp_executesql @ReadCounts,
            N'@c bigint OUTPUT, @p bigint OUTPUT, @s bigint OUTPUT',
            @Customers OUTPUT, @Products OUTPUT, @Sales OUTPUT;

        IF @Customers = 0 OR @Products = 0 OR @Sales = 0
            THROW 51008, 'An imported table is empty. Check the CSV files.', 1;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;

-- Compare with the tutorial snapshot. Other dataset versions may differ.
SELECT DB_NAME() AS database_name,
       v.gold_object, v.actual_rows, v.sample_rows,
       CASE WHEN v.actual_rows = v.sample_rows THEN 'MATCH' ELSE 'REVIEW' END AS comparison
FROM (VALUES
    (1, 'gold.dim_customers', @Customers, 18484),
    (2, 'gold.dim_products',  @Products,    295),
    (3, 'gold.fact_sales',    @Sales,     60398)
) AS v(display_order, gold_object, actual_rows, sample_rows)
ORDER BY v.display_order;
