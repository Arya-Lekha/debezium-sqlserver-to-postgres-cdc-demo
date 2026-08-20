-- =========================================================
-- Run this against SQL Server (sqlserver container) to set
-- up the sample database, table, and CDC.
--
-- sqlcmd -S localhost -U sa -P 'Passw0rd!' -i sql/01_setup_sqlserver.sql
-- =========================================================

-- 1. Create the sample database
IF DB_ID('testdb') IS NULL
    CREATE DATABASE testdb;
GO

USE testdb;
GO

-- 2. Enable CDC at the database level (safe to run again)
IF NOT EXISTS (SELECT 1 FROM sys.databases WHERE name = 'testdb' AND is_cdc_enabled = 1)
    EXEC sys.sp_cdc_enable_db;
GO

-- 3. Sample table: customers
-- Disable table-level CDC before dropping, so this script is rerunnable.
IF EXISTS (SELECT 1 FROM cdc.change_tables WHERE source_object_id = OBJECT_ID('dbo.customers'))
    EXEC sys.sp_cdc_disable_table @source_schema = 'dbo', @source_name = 'customers', @capture_instance = 'dbo_customers';
GO

IF OBJECT_ID('dbo.customers', 'U') IS NOT NULL
    DROP TABLE dbo.customers;
GO

CREATE TABLE dbo.customers (
    id          INT PRIMARY KEY,
    name        VARCHAR(100)  NOT NULL,
    email       VARCHAR(100)  NOT NULL,
    updated_at  DATETIME      DEFAULT GETDATE()
);
GO

-- 4. Enable CDC on the table
EXEC sys.sp_cdc_enable_table
    @source_schema = 'dbo',
    @source_name   = 'customers',
    @role_name     = NULL;
GO

-- 5. A second sample table, to show CDC works across multiple tables
IF EXISTS (SELECT 1 FROM cdc.change_tables WHERE source_object_id = OBJECT_ID('dbo.orders'))
    EXEC sys.sp_cdc_disable_table @source_schema = 'dbo', @source_name = 'orders', @capture_instance = 'dbo_orders';
GO

IF OBJECT_ID('dbo.orders', 'U') IS NOT NULL
    DROP TABLE dbo.orders;
GO

CREATE TABLE dbo.orders (
    order_id    INT PRIMARY KEY,
    customer_id INT NOT NULL,
    product     VARCHAR(100) NOT NULL,
    amount      DECIMAL(10,2) NOT NULL,
    order_date  DATETIME DEFAULT GETDATE()
);
GO

EXEC sys.sp_cdc_enable_table
    @source_schema = 'dbo',
    @source_name   = 'orders',
    @role_name     = NULL;
GO

-- 6. Seed data
INSERT INTO dbo.customers (id, name, email) VALUES
 (1, 'Anjali Nair',  'anjali@example.com'),
 (2, 'Rahul Menon',  'rahul@example.com'),
 (3, 'Devesh Kumar', 'devesh@example.com');
GO

INSERT INTO dbo.orders (order_id, customer_id, product, amount) VALUES
 (101, 1, 'Laptop',     55000.00),
 (102, 2, 'Headphones',  2500.00);
GO

PRINT 'Setup complete: testdb, dbo.customers, dbo.orders, CDC enabled.';
