Mini Inventory Management Application

A small inventory application that records stock receipts (GRN) and stock issues (ISS), values stock using the weighted average cost method, and provides stock reports.

Layer	Technology
Backend	ASP.NET Core 8 Web API (MVC controllers), Entity Framework Core 8, Dapper
Database	SQL Server 2019 (works with LocalDB / Express / Developer / Enterprise)
Frontend	Angular 17 (standalone components, signals, new control flow), plain CSS

Scope delivered: Part A (Masters), Part B (Transactions), Part C (Reports), Part D (SQL answers) and Part E (Angular Current Stock screen).

Table of Contents
Project Structure
Prerequisites
Setup
API Overview
Frontend (Part E)
Design Decisions and Assumptions
How Negative Stock Is Prevented
How Duplicate Document Numbers Are Prevented
Testing Guide
Known Limitations
What I Would Improve With More Time
Project Structure
text
├── InventoryManagement.sln
├── InventoryApi/                           # ASP.NET Core 8 Web API
│   ├── Controllers/
│   │   ├── ItemsController.cs              # Part A: Item master (create, update, get, list + paging/search)
│   │   ├── WarehousesController.cs         # Part A: Warehouse master (create, update, get, list + paging/search)
│   │   ├── StockTransactionsController.cs  # Part B: GRN, Stock Issue, List, GetById, Cancel
│   │   └── ReportsController.cs            # Part C: Current Stock and Stock Ledger
│   ├── Data/
│   │   ├── InventoryDbContext.cs           # EF Core DbContext, constraints, indexes, seed
│   │   └── Migrations/                     # EF Core migrations
│   ├── Models/
│   │   ├── Entities/                       # Item, Warehouse, StockTransaction, StockTransactionLine,
│   │   │                                   # WarehouseStock, DocumentSequence
│   │   └── DTOs/                           # Request/response models
│   ├── Services/
│   │   ├── StockTransactionService.cs      # Calls the stored procedures, maps errors, reloads the document
│   │   ├── ReportService.cs                # Calls the report stored procedures (Dapper)
│   │   └── BusinessValidationException.cs
│   ├── appsettings.json
│   └── Program.cs
├── inventory-ui/                           # Angular 17 frontend (Part E)
│   ├── src/app/
│   │   ├── models/api.models.ts            # DTO interfaces matching the API (camelCase JSON)
│   │   ├── services/
│   │   │   ├── report.service.ts           # GET /api/reports/current-stock
│   │   │   ├── master-data.service.ts      # GET /api/items and /api/warehouses (active only, all pages)
│   │   │   └── error-message.ts            # HTTP error -> user-friendly message
│   │   └── components/current-stock/       # The Current Stock screen (ts, html, css)
│   ├── proxy.conf.json                     # Dev proxy: /api -> .NET API
│   ├── angular.json, package.json, tsconfig*.json
│   └── README.md
├── database.sql                            # Full SQL Server script: tables, constraints, indexes, TVP types, stored procedures
├── sql-answers.sql                         # Part D: SQL answers and index explanations
├── api-requests.http                       # Sample HTTP requests for all endpoints
└── README.md
Prerequisites
.NET 8 SDK
SQL Server (LocalDB, Express, Developer or Enterprise) and SSMS or sqlcmd
Node.js 18.19+ (or 20+) and npm
Setup
1. Configure the connection string

Update InventoryApi/appsettings.json (ConnectionStrings:DefaultConnection) to point to your SQL Server instance (the default is localhost\SQL2019):

json
"DefaultConnection": "Server=localhost\\SQL2019;Database=MiniInventoryDb;Trusted_Connection=True;TrustServerCertificate=True;MultipleActiveResultSets=True"
2. Create the database

Run database.sql against your SQL Server instance (SSMS, or sqlcmd):

bash
sqlcmd -S "localhost\SQL2019" -E -i database.sql

The script creates MiniInventoryDb, all tables, foreign keys, CHECK constraints, indexes, the table-valued parameter types, all stored procedures, and the DocumentSequences seed rows (GRN, ISS).

The script is written for a fresh database. To start over, drop MiniInventoryDb and run it again.

3. Run the API
bash
dotnet run --project InventoryApi
HTTP: http://localhost:5019
HTTPS: https://localhost:7137
Swagger UI (Development): http://localhost:5019/swagger
4. Run the Angular app
bash
cd inventory-ui
npm install
npm start

Open http://localhost:4200.

How the UI reaches the API: in development the UI calls relative URLs (/api/...), and inventory-ui/proxy.conf.json forwards them to the API, so no CORS configuration is needed. If your API runs on a different port, edit target in proxy.conf.json:

json
{
  "/api": {
    "target": "http://localhost:5019",
    "secure": false,
    "changeOrigin": true
  }
}

Production build: npm run build (output in inventory-ui/dist/inventory-ui). Set apiBaseUrl in src/environments/environment.prod.ts and enable CORS on the API, or host both behind one origin.

5. Try the API

Use api-requests.http (VS Code REST Client, Visual Studio or JetBrains Rider) or Swagger UI.

API Overview

All responses are JSON (camelCase). Validation failures return HTTP 400 with { "message": "...", "errors": [...] }; unknown records return 404.

Area	Method and route	Purpose
Items	GET /api/items?search=&isActive=&page=&pageSize=	Paged list; search by code or name
	GET /api/items/{id}	Get by id
	POST /api/items	Create
	PUT /api/items/{id}	Update
Warehouses	GET /api/warehouses?search=&isActive=&page=&pageSize=	Paged list; search by code or name
	GET /api/warehouses/{id}	Get by id
	POST /api/warehouses	Create
	PUT /api/warehouses/{id}	Update
Transactions	GET /api/transactions?documentType=&warehouseId=&includeCancelled=&page=&pageSize=	Paged list with lines
	GET /api/transactions/{id}	Get one document with lines
	POST /api/transactions/receipts	Create a stock receipt (GRN)
	POST /api/transactions/issues	Create a stock issue (ISS)
	POST /api/transactions/{id}/cancel	Cancel a document and reverse its stock effect
Reports	GET /api/reports/current-stock?warehouseId=&itemId=&includeZeroStock=	Current stock per item and warehouse, with total value
	GET /api/reports/stock-ledger?itemId=&warehouseId=&fromDate=&toDate=	Opening balance, movements with running balance, closing balance

Paging: pageSize defaults to 20 and is capped at 100.

Frontend (Part E)

One screen: the Current Stock report.

Filters: Warehouse and Item dropdowns (active records only; all pages of the paged list endpoints are fetched so the dropdowns stay complete), plus Search and Clear buttons. An optional "Include zero stock" checkbox maps to the API's includeZeroStock.
Grid: item code, item name, warehouse, quantity, average rate and value.
Total row: the grid footer shows the report's total value.
Sorting: click any column header; click again to reverse (Enter key also works). Sorting is client-side.
States: a loading indicator while data loads, a clear error message with a Retry link when a call fails (the API's own message is shown), and an empty-state message when nothing matches the filters.
Number formatting: quantity 1.0-4, rate 1.2-4, value 1.2-2; right-aligned with tabular figures.
Architecture: API calls live only in services (report.service.ts, master-data.service.ts); the component handles state and presentation only.
Request handling: a new search cancels any in-flight request, so a slow older response can never overwrite a newer one.
Design Decisions and Assumptions
Architecture
MVC structure without views. Entities and DTOs live under Models/, endpoints under Controllers/. Master controllers use Dapper with stored procedures (with SP-side paging); transaction reads use EF Core projections.
Materialized WarehouseStocks table plus immutable history. StockTransactions and StockTransactionLines are the audit trail. A saved document is never edited; it can only be cancelled (IsCancelled = 1), which reverses its stock impact. WarehouseStocks holds the current Quantity, TotalValue and WeightedAvgRate per (ItemId, WarehouseId), so issues and the Current Stock report are fast lookups instead of a re-scan of the full history.
TotalValue is stored with Quantity. Keeping the value avoids cumulative rounding drift in the average rate. When quantity reaches exactly 0, value and rate reset cleanly to 0.
All-or-nothing saving via stored procedures. usp_CreateStockReceipt, usp_CreateStockIssue and usp_CancelStockTransaction use table-valued parameters (StockReceiptLineType, StockIssueLineType) inside an explicit transaction with SET XACT_ABORT ON. If any line fails, the whole document is rolled back, including the document-number increment.
Reports via stored procedures. usp_GetCurrentStockReport filters by warehouse and item. usp_GetStockLedgerReport computes the opening balance before fromDate and uses SUM(...) OVER (ORDER BY ...) for the running balance. Cancelled documents are excluded from both.
Error mapping. Stored procedures raise error 50001 for validation failures (mapped to HTTP 400 with the exact message) and 50002 for "not found" (mapped to HTTP 404).
Business-rule assumptions
Valuation. A receipt recalculates the average: (existing value + line value) / (existing qty + line qty), rounded to 4 decimals. An issue is valued at the current average of that item in that warehouse. The rate stored on an issue line is the average at the time of issue.
Exact drain rule. If an issue takes the entire remaining quantity, the line value is the whole remaining TotalValue (not qty x rounded rate), so no rounding residue is left behind.
Quantity and rate must be greater than zero. Enforced in the stored procedures with line-numbered messages (for example Line 2: rate must be greater than zero.). Items and warehouses must exist and be active for new documents.
Cancellation.
Cancelling a receipt removes that receipt's quantity and original line value; it is refused with HTTP 400 if that would make stock negative.
Cancelling an issue puts the quantity back at the issue's original line value.
A document can only be cancelled once.
If other documents were posted in between, the average after a cancellation is computed from the remaining quantity and value, which is the correct weighted average of what is left.
Document numbers. GRN-000001 and ISS-000001 style, per type. Failed requests and cancellations do not consume numbers.
Precision. Quantity, rate and value are DECIMAL(18,4); inputs are rounded to 4 decimals.
Dates. Reports filter on TransactionDate; toDate is inclusive of the whole day (up to 23:59:59.9999999).
Current Stock report. Rows with zero quantity are hidden by default (includeZeroStock=true shows them). The total value is the sum of the returned rows.
Soft deactivation. Masters are never deleted, only deactivated. Inactive masters stay visible in historical documents and ledgers but cannot be used in new documents.
How Negative Stock Is Prevented

Prevention is layered, so correctness does not depend on a single mechanism:

Pessimistic row locking inside the transaction.
Before any stock is read, the procedure locks the affected WarehouseStocks rows:
sql
SELECT ... FROM WarehouseStocks WITH (UPDLOCK, HOLDLOCK)
WHERE WarehouseId = @WarehouseId AND ItemId = @LockItemId;
Rows are locked in ascending ItemId order (deterministic order), so two documents touching the same items always acquire locks in the same sequence. This prevents deadlocks.
If two issue requests for the same item and warehouse arrive at the same moment, request B blocks on the UPDLOCK until request A commits or rolls back. B then reads A's committed quantity and fails with HTTP 400 (insufficient stock) if there is not enough left. Because the stock check and the update happen under the same lock, there is no window for a race.
HOLDLOCK (serializable range lock) also covers the case where the stock row does not exist yet.
Validation against the locked quantity. The check Available < Requested is done in the procedure on the locked values, line by line, so multiple lines for the same item in one document are checked cumulatively.
Database CHECK constraints as a hard safety net. WarehouseStocks has CHECK (Quantity >= 0) and CHECK (TotalValue >= 0), so even a bug in application logic cannot persist negative stock.
Receipt cancellation check. Cancelling a GRN takes the same locks and verifies Available >= line quantity before reversing; otherwise it returns HTTP 400.
How Duplicate Document Numbers Are Prevented
A DocumentSequences table holds one row per document type (GRN, ISS).
Inside the same transaction as the save, the procedure increments the counter and captures the new value in one statement:
sql
UPDATE DocumentSequences
SET @NextNum = LastNumber = LastNumber + 1
WHERE DocumentType = N'GRN';   -- or N'ISS'
That UPDATE takes an exclusive row lock on the sequence row, held until the transaction ends. Concurrent saves of the same type queue on that row, so each gets a distinct number.
Because the increment is part of the document's transaction, a failed save rolls back the number too, so numbers stay gap-free.
A UNIQUE constraint (UX_StockTransactions_DocumentNo) on StockTransactions.DocumentNo acts as a final backstop.
Testing Guide

Use api-requests.http. A good manual test sequence on a fresh database:

Create a few items (including one inactive) and warehouses (including one inactive).
Weighted average: receive 100 @ 50, then 50 @ 56 into the same warehouse. The average must become 52 ((5000 + 2800) / 150). Issue 30; the issue is valued at 52 and the average stays 52.
Rounding: receive at a rate such as 60.3333 and check the average is rounded to 4 decimals.
Exact drain: issue the full remaining quantity of an item; its quantity, value and rate become 0 and it disappears from the Current Stock report unless includeZeroStock=true.
Separate warehouses: the same item has an independent quantity and average in each warehouse.
Cancellation: cancel an issue (stock returns at the original value); cancel a receipt that is safe; then try cancelling a receipt whose stock has already been issued (expect HTTP 400); cancel an already cancelled document (400); cancel an unknown id (404).
Validation (all HTTP 400, nothing saved): quantity or rate 0, inactive item, inactive warehouse, unknown item or warehouse, empty lines, and insufficient stock on line 2 of a document whose line 1 is valid (proves all-or-nothing).
Reports: Current Stock with each filter combination; Stock Ledger for a full month and for a range that starts mid-month (non-zero opening balance); confirm the ledger closing balance equals the Current Stock quantity; confirm cancelled documents do not appear in the ledger.
Frontend: check filters, Search/Clear, column sorting, the total row, the empty-state message (for example, filter on an item with no stock), the loading indicator, and the error message (stop the API and click Search).
Concurrency (optional): fire two issue requests for the same item at the same time with a combined quantity larger than the stock; exactly one must succeed.
Known Limitations
Costing follows posting order, not document date. The weighted average is updated in the order documents are saved. A back-dated document is placed correctly in the Stock Ledger (which sorts by date), but it does not retroactively re-value issues that were posted earlier.
No authentication or authorization. All endpoints are open.
No automated tests yet. Verification is manual via the .http file and Swagger.
Client-side sorting in the Angular grid is fine for report-sized result sets; very large result sets would need server-side sorting and paging.
What I Would Improve With More Time
Automated tests: xUnit with Testcontainers for SQL Server, including parallel Task.WhenAll issue requests to stress-test the locking and document numbering; Angular component and service tests.
Retroactive costing for back-dated documents: recompute the cost chain from the affected date forward, or restrict posting to open periods.
Authentication and audit trail: JWT authentication with CreatedBy / CancelledBy tracking on masters and transactions.
Optimistic concurrency on masters: a rowversion column on Items and Warehouses to detect concurrent edits.
Frontend: server-side sorting and paging for large reports, export to CSV/Excel, and screens for masters and transactions (currently these work through the API only).
Operations: structured logging, health checks, a Docker Compose setup for the API, SQL Server and UI, and a CI pipeline running the tests.