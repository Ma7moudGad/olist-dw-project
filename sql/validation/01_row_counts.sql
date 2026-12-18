-- 01: Read-only row counts: source baselines vs loaded SQL Server.
-- REVIEW differences against etl.ErrorRows and transformation/dedup rules.
USE OlistDW;
GO
WITH RowCounts AS (
    SELECT 'stg.Orders' AS TableName, CAST(99441 AS BIGINT) AS ExpectedRows, COUNT_BIG(*) AS ActualRows FROM stg.Orders
    UNION ALL SELECT 'stg.Customers', 99441, COUNT_BIG(*) FROM stg.Customers
    UNION ALL SELECT 'stg.OrderItems', 112650, COUNT_BIG(*) FROM stg.OrderItems
    UNION ALL SELECT 'stg.Payments', 103886, COUNT_BIG(*) FROM stg.Payments
    UNION ALL SELECT 'stg.Reviews', 99224, COUNT_BIG(*) FROM stg.Reviews
    UNION ALL SELECT 'stg.Products', 32951, COUNT_BIG(*) FROM stg.Products
    UNION ALL SELECT 'stg.Sellers', 3095, COUNT_BIG(*) FROM stg.Sellers
    UNION ALL SELECT 'stg.Geolocation', 1000163, COUNT_BIG(*) FROM stg.Geolocation
    UNION ALL SELECT 'stg.CategoryTranslation', 71, COUNT_BIG(*) FROM stg.CategoryTranslation
    UNION ALL SELECT 'stg.GeoDedup', (SELECT COUNT(DISTINCT geolocation_zip_code_prefix) FROM stg.Geolocation), COUNT_BIG(*) FROM stg.GeoDedup
    UNION ALL SELECT 'stg.CustomerMap', (SELECT COUNT(DISTINCT customer_id) FROM stg.Customers), COUNT_BIG(*) FROM stg.CustomerMap
    UNION ALL SELECT 'dim.Dim_Customer', (SELECT COUNT(DISTINCT customer_unique_id) + 1 FROM stg.Customers), COUNT_BIG(*) FROM dim.Dim_Customer
    UNION ALL SELECT 'dim.Dim_Product', (SELECT COUNT(DISTINCT product_id) + 1 FROM stg.Products), COUNT_BIG(*) FROM dim.Dim_Product
    UNION ALL SELECT 'dim.Dim_Seller', (SELECT COUNT(DISTINCT seller_id) + 1 FROM stg.Sellers), COUNT_BIG(*) FROM dim.Dim_Seller
    UNION ALL SELECT 'dim.Dim_PaymentType', (SELECT COUNT(DISTINCT payment_type) + 1 FROM stg.Payments), COUNT_BIG(*) FROM dim.Dim_PaymentType
    UNION ALL SELECT 'fact.Fact_Orders', (SELECT COUNT(DISTINCT order_id) FROM stg.Orders), COUNT_BIG(*) FROM fact.Fact_Orders
    UNION ALL SELECT 'fact.Fact_OrderItems', (SELECT COUNT_BIG(*) FROM stg.OrderItems), COUNT_BIG(*) FROM fact.Fact_OrderItems
    UNION ALL SELECT 'fact.Fact_Payments', (SELECT COUNT_BIG(*) FROM stg.Payments), COUNT_BIG(*) FROM fact.Fact_Payments
)
SELECT TableName, ExpectedRows, ActualRows,
       ActualRows - ExpectedRows AS Difference,
       CASE WHEN ActualRows = ExpectedRows THEN 'PASS' ELSE 'REVIEW' END AS ValidationStatus
FROM RowCounts ORDER BY TableName;
GO
