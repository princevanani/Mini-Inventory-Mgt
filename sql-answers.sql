-- Part D: SQL Questions

-- 1. List items whose stock is below 20 units in any warehouse.
SELECT
    i.Id          AS ItemId,
    i.Code        AS ItemCode,
    i.Name        AS ItemName,
    i.UOM,
    w.Id          AS WarehouseId,
    w.Code        AS WarehouseCode,
    w.Name        AS WarehouseName,
    ws.Quantity   AS CurrentStock
FROM WarehouseStocks ws
INNER JOIN Items i      ON i.Id = ws.ItemId
INNER JOIN Warehouses w ON w.Id = ws.WarehouseId
WHERE i.IsActive = 1
  AND w.IsActive = 1
  AND ISNULL(ws.Quantity,0) < 20
ORDER BY ws.Quantity ASC, i.Code, w.Code;

-- 2. Find the top 5 most issued items (by quantity) in a given month.
DECLARE @Year  INT = 2026;
DECLARE @Month INT = 11;

DECLARE @MonthStart     DATE = DATEFROMPARTS(@Year, @Month, 1);
DECLARE @NextMonthStart DATE = DATEADD(MONTH, 1, @MonthStart);

SELECT TOP (5)
    i.Id              AS ItemId,
    i.Code            AS ItemCode,
    i.Name            AS ItemName,
    i.UOM,
    SUM(l.Quantity)   AS TotalIssuedQuantity
FROM StockTransactionLines l
INNER JOIN StockTransactions t ON t.Id = l.StockTransactionId
INNER JOIN Items i             ON i.Id = l.ItemId
WHERE t.DocumentType = 'ISS'
  AND t.IsCancelled = 0
  AND t.TransactionDate >= @MonthStart
  AND t.TransactionDate <  @NextMonthStart
GROUP BY i.Id, i.Code, i.Name, i.UOM
ORDER BY TotalIssuedQuantity DESC;


-- 3. Indexes to create on transaction tables, with a one-line reason for each.

-- Ensures document numbers (e.g. GRN-000001, ISS-000001) are strictly unique and enables O(log n) lookup by DocumentNo.
CREATE UNIQUE INDEX UX_StockTransactions_DocumentNo
    ON StockTransactions (DocumentNo);

-- Speeds up Stock Ledger and warehouse-filtered date-range queries while excluding cancelled documents.
CREATE INDEX IX_StockTransactions_Warehouse_Date_Cancelled
    ON StockTransactions (WarehouseId, TransactionDate, IsCancelled);

-- Speeds up monthly/date-range reporting by document type (such as top issued items in a given month) while filtering out cancelled documents.
CREATE INDEX IX_StockTransactions_Type_Date_Cancelled
    ON StockTransactions (DocumentType, TransactionDate, IsCancelled);

-- Speeds up joining and filtering transaction lines by ItemId (e.g., Stock Ledger for one item and item-level aggregations).
CREATE INDEX IX_StockTransactionLines_Item_Transaction
    ON StockTransactionLines (ItemId, StockTransactionId);
