-- 02: Read-only uniqueness checks. Expected duplicate GROUPS = zero.
-- PK/UQ constraints independently enforce several of these rules.
USE OlistDW;
GO
WITH Checks AS (
 SELECT 'dim.Dim_Customer.customer_unique_id' AS KeyName, COUNT_BIG(*) AS DuplicateGroups FROM (SELECT customer_unique_id FROM dim.Dim_Customer GROUP BY customer_unique_id HAVING COUNT_BIG(*) > 1) d
 UNION ALL SELECT 'dim.Dim_Product.product_id', COUNT_BIG(*) FROM (SELECT product_id FROM dim.Dim_Product GROUP BY product_id HAVING COUNT_BIG(*) > 1) d
 UNION ALL SELECT 'dim.Dim_Seller.seller_id', COUNT_BIG(*) FROM (SELECT seller_id FROM dim.Dim_Seller GROUP BY seller_id HAVING COUNT_BIG(*) > 1) d
 UNION ALL SELECT 'dim.Dim_PaymentType.payment_type', COUNT_BIG(*) FROM (SELECT payment_type FROM dim.Dim_PaymentType GROUP BY payment_type HAVING COUNT_BIG(*) > 1) d
 UNION ALL SELECT 'fact.Fact_Orders.order_id', COUNT_BIG(*) FROM (SELECT order_id FROM fact.Fact_Orders GROUP BY order_id HAVING COUNT_BIG(*) > 1) d
 UNION ALL SELECT 'fact.Fact_OrderItems.order_id+order_item_id', COUNT_BIG(*) FROM (SELECT order_id,order_item_id FROM fact.Fact_OrderItems GROUP BY order_id,order_item_id HAVING COUNT_BIG(*) > 1) d
 UNION ALL SELECT 'fact.Fact_Payments.order_id+payment_sequential', COUNT_BIG(*) FROM (SELECT order_id,payment_sequential FROM fact.Fact_Payments GROUP BY order_id,payment_sequential HAVING COUNT_BIG(*) > 1) d
 UNION ALL SELECT 'stg.GeoDedup.zip_code_prefix', COUNT_BIG(*) FROM (SELECT zip_code_prefix FROM stg.GeoDedup GROUP BY zip_code_prefix HAVING COUNT_BIG(*) > 1) d
 UNION ALL SELECT 'stg.CustomerMap.customer_id', COUNT_BIG(*) FROM (SELECT customer_id FROM stg.CustomerMap GROUP BY customer_id HAVING COUNT_BIG(*) > 1) d
)
SELECT KeyName, DuplicateGroups,
       CASE WHEN DuplicateGroups = 0 THEN 'PASS' ELSE 'FAIL' END AS ValidationStatus
FROM Checks ORDER BY KeyName;
GO
