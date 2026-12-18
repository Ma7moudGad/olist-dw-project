-- 03: Read-only foreign-key integrity and Unknown-member checks.
USE OlistDW;
GO
WITH Checks AS (
 SELECT 'Fact_Orders -> Dim_Customer' AS Relationship, COUNT_BIG(*) AS OrphanRows FROM fact.Fact_Orders f LEFT JOIN dim.Dim_Customer d ON f.CustomerKey=d.CustomerKey WHERE d.CustomerKey IS NULL
 UNION ALL SELECT 'Fact_OrderItems -> Fact_Orders',COUNT_BIG(*) FROM fact.Fact_OrderItems f LEFT JOIN fact.Fact_Orders o ON f.order_id=o.order_id WHERE o.order_id IS NULL
 UNION ALL SELECT 'Fact_OrderItems -> Dim_Product',COUNT_BIG(*) FROM fact.Fact_OrderItems f LEFT JOIN dim.Dim_Product d ON f.ProductKey=d.ProductKey WHERE d.ProductKey IS NULL
 UNION ALL SELECT 'Fact_OrderItems -> Dim_Seller',COUNT_BIG(*) FROM fact.Fact_OrderItems f LEFT JOIN dim.Dim_Seller d ON f.SellerKey=d.SellerKey WHERE d.SellerKey IS NULL
 UNION ALL SELECT 'Fact_Payments -> Fact_Orders',COUNT_BIG(*) FROM fact.Fact_Payments f LEFT JOIN fact.Fact_Orders o ON f.order_id=o.order_id WHERE o.order_id IS NULL
 UNION ALL SELECT 'Fact_Payments -> Dim_PaymentType',COUNT_BIG(*) FROM fact.Fact_Payments f LEFT JOIN dim.Dim_PaymentType d ON f.PaymentTypeKey=d.PaymentTypeKey WHERE d.PaymentTypeKey IS NULL
 UNION ALL SELECT 'CustomerMap -> Dim_Customer',COUNT_BIG(*) FROM stg.CustomerMap m LEFT JOIN dim.Dim_Customer d ON m.CustomerKey=d.CustomerKey WHERE d.CustomerKey IS NULL
)
SELECT Relationship, OrphanRows, CASE WHEN OrphanRows=0 THEN 'PASS' ELSE 'FAIL' END AS ValidationStatus FROM Checks;
GO
WITH Members AS (
 SELECT 'Dim_Customer' AS DimensionName, COUNT_BIG(*) AS UnknownMemberRows FROM dim.Dim_Customer WHERE CustomerKey=-1
 UNION ALL SELECT 'Dim_Product',COUNT_BIG(*) FROM dim.Dim_Product WHERE ProductKey=-1
 UNION ALL SELECT 'Dim_Seller',COUNT_BIG(*) FROM dim.Dim_Seller WHERE SellerKey=-1
 UNION ALL SELECT 'Dim_PaymentType',COUNT_BIG(*) FROM dim.Dim_PaymentType WHERE PaymentTypeKey=-1
)
SELECT DimensionName, UnknownMemberRows, CASE WHEN UnknownMemberRows=1 THEN 'PASS' ELSE 'FAIL' END AS ValidationStatus FROM Members;
GO
SELECT 'Fact_Orders.UnknownCustomer' AS CheckName, COUNT_BIG(*) AS MappedRows FROM fact.Fact_Orders WHERE CustomerKey=-1
UNION ALL SELECT 'Fact_OrderItems.UnknownProduct',COUNT_BIG(*) FROM fact.Fact_OrderItems WHERE ProductKey=-1
UNION ALL SELECT 'Fact_OrderItems.UnknownSeller',COUNT_BIG(*) FROM fact.Fact_OrderItems WHERE SellerKey=-1
UNION ALL SELECT 'Fact_Payments.UnknownPaymentType',COUNT_BIG(*) FROM fact.Fact_Payments WHERE PaymentTypeKey=-1;
GO
