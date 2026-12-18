-- 05: SQL equivalents for candidate Power BI measures.
-- Approval needed for revenue status filters, net_amount formula and delivery date semantics.
USE OlistDW;
GO
-- Sales and item totals: aligns with Measure Register's draft SUM(price) / SUM(freight_value).
SELECT SUM(CAST(price AS DECIMAL(19,2))) AS TotalRevenue,
       SUM(CAST(freight_value AS DECIMAL(19,2))) AS TotalFreight,
       SUM(CAST(net_amount AS DECIMAL(19,2))) AS NetSales,
       COUNT_BIG(*) AS ItemsSold FROM fact.Fact_OrderItems;
GO
SELECT COUNT(DISTINCT order_id) AS Orders FROM fact.Fact_Orders;
GO
SELECT CAST((SELECT SUM(CAST(price AS DECIMAL(19,4))) FROM fact.Fact_OrderItems) /
            NULLIF((SELECT CAST(COUNT(DISTINCT order_id) AS DECIMAL(19,4)) FROM fact.Fact_Orders),0)
       AS DECIMAL(19,4)) AS AverageOrderValue;
GO
-- Delivery rules below are preliminary: DATEDIFF(DAY...) follows calendar-day boundaries.
SELECT COUNT_BIG(*) AS DeliveredWithValidDates,
       AVG(CAST(delivery_days AS DECIMAL(19,4))) AS AvgDeliveryDays
FROM fact.Fact_Orders WHERE order_status='delivered' AND delivery_days>=0 AND delivered_customer_date IS NOT NULL;
GO
SELECT COUNT_BIG(*) AS EligibleOnTimeOrders,
       SUM(CASE WHEN is_late=1 THEN 1 ELSE 0 END) AS LateOrders,
       SUM(CASE WHEN is_late=0 THEN 1 ELSE 0 END) AS OnTimeOrders,
       CAST(100.0*SUM(CASE WHEN is_late=0 THEN 1 ELSE 0 END)/NULLIF(COUNT_BIG(*),0) AS DECIMAL(19,4)) AS OnTimePct
FROM fact.Fact_Orders WHERE order_status='delivered' AND delivery_days>=0 AND delivered_customer_date IS NOT NULL
 AND estimated_delivery_date IS NOT NULL AND is_late IS NOT NULL;
GO
SELECT COUNT_BIG(*) AS RatedOrders,AVG(CAST(review_score AS DECIMAL(19,4))) AS AvgReviewScore,
       CAST(100.0*SUM(CASE WHEN review_score=5 THEN 1 ELSE 0 END)/NULLIF(COUNT_BIG(*),0) AS DECIMAL(19,4)) AS FiveStarPct
FROM fact.Fact_Orders WHERE review_score BETWEEN 1 AND 5;
GO
WITH CustomerOrders AS (
 SELECT CustomerKey,COUNT(DISTINCT order_id) AS Orders FROM fact.Fact_Orders WHERE CustomerKey<>-1 GROUP BY CustomerKey
)
SELECT COUNT_BIG(*) AS UniquePurchasingCustomers,SUM(CASE WHEN Orders>1 THEN 1 ELSE 0 END) AS RepeatCustomers,
 CAST(100.0*SUM(CASE WHEN Orders>1 THEN 1 ELSE 0 END)/NULLIF(COUNT_BIG(*),0) AS DECIMAL(19,4)) AS RepeatCustomerRatePct
FROM CustomerOrders;
GO
SELECT SUM(CAST(payment_value AS DECIMAL(19,2))) AS TotalPaymentValue FROM fact.Fact_Payments;
GO
SELECT YEAR(o.purchase_date) AS OrderYear,COUNT(DISTINCT o.order_id) AS Orders,
 SUM(CAST(i.price AS DECIMAL(19,2))) AS TotalRevenue,
 SUM(CAST(i.freight_value AS DECIMAL(19,2))) AS TotalFreight
FROM fact.Fact_Orders o LEFT JOIN fact.Fact_OrderItems i ON o.order_id=i.order_id
GROUP BY YEAR(o.purchase_date) ORDER BY OrderYear;
GO
SELECT c.state AS CustomerState,COUNT(DISTINCT o.order_id) AS Orders,
 SUM(CAST(i.price AS DECIMAL(19,2))) AS TotalRevenue
FROM fact.Fact_Orders o JOIN dim.Dim_Customer c ON o.CustomerKey=c.CustomerKey
 LEFT JOIN fact.Fact_OrderItems i ON o.order_id=i.order_id
GROUP BY c.state ORDER BY c.state;
GO
