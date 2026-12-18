-- 04: Read-only rejection, audit and data validity checks.
-- Do not sum multiple audit stages together as they may count the same rows more than once.
USE OlistDW;
GO
SELECT RunID,PackageName,SourceTable,ErrorReason,COUNT_BIG(*) AS RejectedRows
FROM etl.ErrorRows GROUP BY RunID,PackageName,SourceTable,ErrorReason
ORDER BY RunID,PackageName,RejectedRows DESC;
GO
SELECT TOP (100) RunID,PackageName,SourceTable,BusinessKey,ErrorReason,LoadTime
FROM etl.ErrorRows ORDER BY LoadTime DESC;
GO
SELECT RunID,PackageName,TaskName,StartTime,EndTime,Status,RowsExtracted,RowsLoaded,RowsRejected,
 CASE WHEN RowsExtracted IS NULL OR RowsLoaded IS NULL OR RowsRejected IS NULL THEN NULL
      ELSE RowsExtracted-RowsLoaded-RowsRejected END AS UnaccountedRows,
 CASE WHEN Status='Failed' THEN 'FAIL'
      WHEN RowsExtracted IS NULL OR RowsLoaded IS NULL OR RowsRejected IS NULL THEN 'UNVERIFIED'
      WHEN RowsExtracted=RowsLoaded+RowsRejected THEN 'PASS'
      ELSE 'REVIEW: may be an aggregation/dedup stage' END AS Reconciliation
FROM etl.AuditLog ORDER BY StartTime DESC;
GO
SELECT COUNT_BIG(*) AS NegativeDeliveryDays FROM fact.Fact_Orders WHERE delivery_days<0;
GO
SELECT order_status,COUNT_BIG(*) AS RowsWithDeliveryMetrics
FROM fact.Fact_Orders
WHERE order_status<>'delivered' AND (delivery_days IS NOT NULL OR is_late IS NOT NULL)
GROUP BY order_status;
GO
SELECT COUNT_BIG(*) AS InvalidReviewScores FROM fact.Fact_Orders
WHERE review_score IS NOT NULL AND (review_score<1 OR review_score>5);
GO
-- IMPORTANT: net_amount business formula is not approved; do not assert it equals price+freight here.
