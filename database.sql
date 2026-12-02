-- ============================================================================
-- Mini Inventory Management Application - Database Script (SQL Server)
-- ============================================================================
-- Creates database MiniInventoryDb, tables, constraints, indexes, and
-- initial document sequence rows for GRN (Stock Receipt) and ISS (Stock Issue).
-- ============================================================================

IF DB_ID(N'MiniInventoryDb') IS NULL
BEGIN
    CREATE DATABASE [MiniInventoryDb];
END
GO

USE [MiniInventoryDb];
GO

-- 1. Master: Items
CREATE TABLE [dbo].[Items] (
    [Id]        INT           IDENTITY(1,1) NOT NULL,
    [Code]      NVARCHAR(50)  NOT NULL,
    [Name]      NVARCHAR(200) NOT NULL,
    [UOM]       NVARCHAR(20)  NOT NULL,
    [IsActive]  BIT           NOT NULL CONSTRAINT [DF_Items_IsActive] DEFAULT (1),
    [CreatedAt] DATETIME2     NOT NULL CONSTRAINT [DF_Items_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [UpdatedAt] DATETIME2     NULL,

    CONSTRAINT [PK_Items] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [UX_Items_Code] UNIQUE ([Code])
);
GO

CREATE INDEX [IX_Items_Name] ON [dbo].[Items] ([Name]);
GO

-- 2. Master: Warehouses
CREATE TABLE [dbo].[Warehouses] (
    [Id]        INT           IDENTITY(1,1) NOT NULL,
    [Code]      NVARCHAR(50)  NOT NULL,
    [Name]      NVARCHAR(200) NOT NULL,
    [IsActive]  BIT           NOT NULL CONSTRAINT [DF_Warehouses_IsActive] DEFAULT (1),
    [CreatedAt] DATETIME2     NOT NULL CONSTRAINT [DF_Warehouses_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [UpdatedAt] DATETIME2     NULL,

    CONSTRAINT [PK_Warehouses] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [UX_Warehouses_Code] UNIQUE ([Code])
);
GO

CREATE INDEX [IX_Warehouses_Name] ON [dbo].[Warehouses] ([Name]);
GO

-- 3. Document Number Sequences (GRN, ISS)
-- Updated atomically inside transactions to prevent duplicate document numbers.
CREATE TABLE [dbo].[DocumentSequences] (
    [DocumentType] NVARCHAR(10) NOT NULL,
    [LastNumber]   INT          NOT NULL CONSTRAINT [DF_DocumentSequences_LastNumber] DEFAULT (0),

    CONSTRAINT [PK_DocumentSequences] PRIMARY KEY CLUSTERED ([DocumentType])
);
GO

INSERT INTO [dbo].[DocumentSequences] ([DocumentType], [LastNumber])
VALUES (N'GRN', 0),
       (N'ISS', 0);
GO

-- 4. Transaction Header: StockTransactions (GRN / ISS)
CREATE TABLE [dbo].[StockTransactions] (
    [Id]              INT           IDENTITY(1,1) NOT NULL,
    [DocumentNo]      NVARCHAR(30)  NOT NULL,
    [DocumentType]    NVARCHAR(10)  NOT NULL,
    [TransactionDate] DATETIME2     NOT NULL,
    [WarehouseId]     INT           NOT NULL,
    [Remarks]         NVARCHAR(500) NULL,
    [IsCancelled]     BIT           NOT NULL CONSTRAINT [DF_StockTransactions_IsCancelled] DEFAULT (0),
    [CancelledAt]     DATETIME2     NULL,
    [CreatedAt]       DATETIME2     NOT NULL CONSTRAINT [DF_StockTransactions_CreatedAt] DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT [PK_StockTransactions] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [UX_StockTransactions_DocumentNo] UNIQUE ([DocumentNo]),
    CONSTRAINT [CK_StockTransactions_DocumentType] CHECK ([DocumentType] IN ('GRN', 'ISS')),
    CONSTRAINT [FK_StockTransactions_Warehouses] FOREIGN KEY ([WarehouseId])
        REFERENCES [dbo].[Warehouses] ([Id]) ON DELETE NO ACTION
);
GO

CREATE INDEX [IX_StockTransactions_Warehouse_Date_Cancelled]
    ON [dbo].[StockTransactions] ([WarehouseId], [TransactionDate], [IsCancelled]);
GO

CREATE INDEX [IX_StockTransactions_Type_Date_Cancelled]
    ON [dbo].[StockTransactions] ([DocumentType], [TransactionDate], [IsCancelled]);
GO

-- 5. Transaction Lines: StockTransactionLines
CREATE TABLE [dbo].[StockTransactionLines] (
    [Id]                 INT            IDENTITY(1,1) NOT NULL,
    [StockTransactionId] INT            NOT NULL,
    [LineNumber]         INT            NOT NULL,
    [ItemId]             INT            NOT NULL,
    [Quantity]           DECIMAL(18, 4) NOT NULL,
    [Rate]               DECIMAL(18, 4) NOT NULL,
    [LineValue]          DECIMAL(18, 4) NOT NULL,

    CONSTRAINT [PK_StockTransactionLines] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_StockTransactionLines_Quantity] CHECK ([Quantity] > 0),
    CONSTRAINT [CK_StockTransactionLines_Rate] CHECK ([Rate] >= 0),
    CONSTRAINT [FK_StockTransactionLines_StockTransactions] FOREIGN KEY ([StockTransactionId])
        REFERENCES [dbo].[StockTransactions] ([Id]) ON DELETE CASCADE,
    CONSTRAINT [FK_StockTransactionLines_Items] FOREIGN KEY ([ItemId])
        REFERENCES [dbo].[Items] ([Id]) ON DELETE NO ACTION
);
GO

CREATE INDEX [IX_StockTransactionLines_StockTransactionId]
    ON [dbo].[StockTransactionLines] ([StockTransactionId]);
GO

CREATE INDEX [IX_StockTransactionLines_Item_Transaction]
    ON [dbo].[StockTransactionLines] ([ItemId], [StockTransactionId]);
GO

-- 6. Materialized Current Stock & Weighted Average Cost per (Item, Warehouse)
CREATE TABLE [dbo].[WarehouseStocks] (
    [Id]              INT            IDENTITY(1,1) NOT NULL,
    [ItemId]          INT            NOT NULL,
    [WarehouseId]     INT            NOT NULL,
    [Quantity]        DECIMAL(18, 4) NOT NULL,
    [WeightedAvgRate] DECIMAL(18, 4) NOT NULL,
    [TotalValue]      DECIMAL(18, 4) NOT NULL,
    [UpdatedAt]       DATETIME2      NOT NULL CONSTRAINT [DF_WarehouseStocks_UpdatedAt] DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT [PK_WarehouseStocks] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [UX_WarehouseStocks_Item_Warehouse] UNIQUE ([ItemId], [WarehouseId]),
    CONSTRAINT [CK_WarehouseStocks_Quantity_NonNegative] CHECK ([Quantity] >= 0),
    CONSTRAINT [CK_WarehouseStocks_TotalValue_NonNegative] CHECK ([TotalValue] >= 0),
    CONSTRAINT [FK_WarehouseStocks_Items] FOREIGN KEY ([ItemId])
        REFERENCES [dbo].[Items] ([Id]) ON DELETE NO ACTION,
    CONSTRAINT [FK_WarehouseStocks_Warehouses] FOREIGN KEY ([WarehouseId])
        REFERENCES [dbo].[Warehouses] ([Id]) ON DELETE NO ACTION
);
GO

CREATE INDEX [IX_WarehouseStocks_WarehouseId]
    ON [dbo].[WarehouseStocks] ([WarehouseId]);
GO

-- ============================================================================
-- Table-Valued Parameter Types
-- ============================================================================

CREATE TYPE [dbo].[StockReceiptLineType] AS TABLE (
    [LineNumber] INT            NOT NULL,
    [ItemId]     INT            NOT NULL,
    [Quantity]   DECIMAL(18, 4) NOT NULL,
    [Rate]       DECIMAL(18, 4) NOT NULL
);
GO

CREATE TYPE [dbo].[StockIssueLineType] AS TABLE (
    [LineNumber] INT            NOT NULL,
    [ItemId]     INT            NOT NULL,
    [Quantity]   DECIMAL(18, 4) NOT NULL
);
GO

-- ============================================================================
-- Stored Procedure 1: usp_CreateStockReceipt (GRN)
-- ============================================================================
CREATE PROCEDURE [dbo].[usp_CreateStockReceipt]
    @TransactionDate DATETIME2,
    @WarehouseId     INT,
    @Remarks         NVARCHAR(500) = NULL,
    @Lines           [dbo].[StockReceiptLineType] READONLY
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NOT EXISTS (SELECT 1 FROM @Lines)
        THROW 50001, 'At least one line is required.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 1. Validate Warehouse exists and is active
        DECLARE @WhCode NVARCHAR(50), @WhActive BIT;
        SELECT @WhCode = [Code], @WhActive = [IsActive]
        FROM [dbo].[Warehouses]
        WHERE [Id] = @WarehouseId;

        IF @WhCode IS NULL
            THROW 50001, 'Warehouse was not found.', 1;

        IF @WhActive = 0
        BEGIN
            DECLARE @WhErr NVARCHAR(300) = CONCAT(N'Warehouse ''', @WhCode, N''' is inactive and cannot be used in a new document.');
            THROW 50001, @WhErr, 1;
        END

        -- 2. Validate every line (item exists, active, quantity > 0, rate > 0)
        DECLARE @ValidationErr NVARCHAR(MAX);
        SELECT TOP (1) @ValidationErr =
            CASE
                WHEN i.[Id] IS NULL       THEN CONCAT(N'Line ', l.[LineNumber], N': item with id ', l.[ItemId], N' was not found.')
                WHEN i.[IsActive] = 0     THEN CONCAT(N'Line ', l.[LineNumber], N': item ''', i.[Code], N''' is inactive and cannot be used in a new document.')
                WHEN l.[Quantity] <= 0    THEN CONCAT(N'Line ', l.[LineNumber], N': quantity must be greater than zero.')
                WHEN l.[Rate] <= 0        THEN CONCAT(N'Line ', l.[LineNumber], N': rate must be greater than zero.')
            END
        FROM @Lines l
        LEFT JOIN [dbo].[Items] i ON i.[Id] = l.[ItemId]
        WHERE i.[Id] IS NULL OR i.[IsActive] = 0 OR l.[Quantity] <= 0 OR l.[Rate] <= 0
        ORDER BY l.[LineNumber];

        IF @ValidationErr IS NOT NULL
            THROW 50001, @ValidationErr, 1;

        -- 3. Lock WarehouseStocks rows in deterministic ItemId order to prevent deadlocks
        CREATE TABLE #LockedStock (
            [ItemId]          INT            PRIMARY KEY,
            [Quantity]        DECIMAL(18, 4) NOT NULL,
            [WeightedAvgRate] DECIMAL(18, 4) NOT NULL,
            [TotalValue]      DECIMAL(18, 4) NOT NULL,
            [ExistsInDb]      BIT            NOT NULL
        );

        DECLARE @LockItemId INT;
        DECLARE lock_cur CURSOR LOCAL FAST_FORWARD FOR
            SELECT DISTINCT [ItemId] FROM @Lines ORDER BY [ItemId];

        OPEN lock_cur;
        FETCH NEXT FROM lock_cur INTO @LockItemId;
        WHILE @@FETCH_STATUS = 0
        BEGIN
            INSERT INTO #LockedStock ([ItemId], [Quantity], [WeightedAvgRate], [TotalValue], [ExistsInDb])
            SELECT [ItemId], [Quantity], [WeightedAvgRate], [TotalValue], 1
            FROM [dbo].[WarehouseStocks] WITH (UPDLOCK, HOLDLOCK)
            WHERE [WarehouseId] = @WarehouseId AND [ItemId] = @LockItemId;

            IF @@ROWCOUNT = 0
            BEGIN
                INSERT INTO #LockedStock ([ItemId], [Quantity], [WeightedAvgRate], [TotalValue], [ExistsInDb])
                VALUES (@LockItemId, 0, 0, 0, 0);
            END

            FETCH NEXT FROM lock_cur INTO @LockItemId;
        END
        CLOSE lock_cur;
        DEALLOCATE lock_cur;

        -- 4. Update stock & weighted average cost per line
        DECLARE @LineNo INT, @ItemId INT, @Qty DECIMAL(18, 4), @Rate DECIMAL(18, 4), @LineVal DECIMAL(18, 4);
        DECLARE line_cur CURSOR LOCAL FAST_FORWARD FOR
            SELECT [LineNumber], [ItemId], ROUND([Quantity], 4), ROUND([Rate], 4)
            FROM @Lines
            ORDER BY [LineNumber];

        OPEN line_cur;
        FETCH NEXT FROM line_cur INTO @LineNo, @ItemId, @Qty, @Rate;
        WHILE @@FETCH_STATUS = 0
        BEGIN
            SET @LineVal = ROUND(@Qty * @Rate, 4);

            UPDATE #LockedStock
            SET [Quantity]        = [Quantity] + @Qty,
                [TotalValue]      = [TotalValue] + @LineVal,
                [WeightedAvgRate] = CASE
                                        WHEN ([Quantity] + @Qty) > 0
                                        THEN ROUND(([TotalValue] + @LineVal) / ([Quantity] + @Qty), 4)
                                        ELSE 0
                                    END
            WHERE [ItemId] = @ItemId;

            FETCH NEXT FROM line_cur INTO @LineNo, @ItemId, @Qty, @Rate;
        END
        CLOSE line_cur;
        DEALLOCATE line_cur;

        -- 5. Atomically generate unique DocumentNo (GRN-000001)
        DECLARE @NextNum INT;
        UPDATE [dbo].[DocumentSequences]
        SET @NextNum = [LastNumber] = [LastNumber] + 1
        WHERE [DocumentType] = N'GRN';

        DECLARE @DocumentNo NVARCHAR(30) = CONCAT(N'GRN-', RIGHT(REPLICATE(N'0', 6) + CAST(@NextNum AS NVARCHAR(10)), 6));

        -- 6. Insert Header & Lines
        INSERT INTO [dbo].[StockTransactions] ([DocumentNo], [DocumentType], [TransactionDate], [WarehouseId], [Remarks], [IsCancelled], [CreatedAt])
        VALUES (@DocumentNo, N'GRN', @TransactionDate, @WarehouseId, NULLIF(LTRIM(RTRIM(@Remarks)), N''), 0, SYSUTCDATETIME());

        DECLARE @TransactionId INT = SCOPE_IDENTITY();

        INSERT INTO [dbo].[StockTransactionLines] ([StockTransactionId], [LineNumber], [ItemId], [Quantity], [Rate], [LineValue])
        SELECT
            @TransactionId,
            [LineNumber],
            [ItemId],
            ROUND([Quantity], 4),
            ROUND([Rate], 4),
            ROUND(ROUND([Quantity], 4) * ROUND([Rate], 4), 4)
        FROM @Lines
        ORDER BY [LineNumber];

        -- 7. Persist WarehouseStocks
        UPDATE ws
        SET ws.[Quantity]        = ls.[Quantity],
            ws.[WeightedAvgRate] = ls.[WeightedAvgRate],
            ws.[TotalValue]      = ls.[TotalValue],
            ws.[UpdatedAt]       = SYSUTCDATETIME()
        FROM [dbo].[WarehouseStocks] ws
        INNER JOIN #LockedStock ls ON ls.[ItemId] = ws.[ItemId]
        WHERE ws.[WarehouseId] = @WarehouseId AND ls.[ExistsInDb] = 1;

        INSERT INTO [dbo].[WarehouseStocks] ([ItemId], [WarehouseId], [Quantity], [WeightedAvgRate], [TotalValue], [UpdatedAt])
        SELECT ls.[ItemId], @WarehouseId, ls.[Quantity], ls.[WeightedAvgRate], ls.[TotalValue], SYSUTCDATETIME()
        FROM #LockedStock ls
        WHERE ls.[ExistsInDb] = 0;

        COMMIT TRANSACTION;

        SELECT @TransactionId AS [TransactionId];
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

-- ============================================================================
-- Stored Procedure 2: usp_CreateStockIssue (ISS)
-- ============================================================================
CREATE PROCEDURE [dbo].[usp_CreateStockIssue]
    @TransactionDate DATETIME2,
    @WarehouseId     INT,
    @Remarks         NVARCHAR(500) = NULL,
    @Lines           [dbo].[StockIssueLineType] READONLY
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NOT EXISTS (SELECT 1 FROM @Lines)
        THROW 50001, 'At least one line is required.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 1. Validate Warehouse exists and is active
        DECLARE @WhCode NVARCHAR(50), @WhActive BIT;
        SELECT @WhCode = [Code], @WhActive = [IsActive]
        FROM [dbo].[Warehouses]
        WHERE [Id] = @WarehouseId;

        IF @WhCode IS NULL
            THROW 50001, 'Warehouse was not found.', 1;

        IF @WhActive = 0
        BEGIN
            DECLARE @WhErr NVARCHAR(300) = CONCAT(N'Warehouse ''', @WhCode, N''' is inactive and cannot be used in a new document.');
            THROW 50001, @WhErr, 1;
        END

        -- 2. Validate basic line inputs
        DECLARE @ValidationErr NVARCHAR(MAX);
        SELECT TOP (1) @ValidationErr =
            CASE
                WHEN i.[Id] IS NULL    THEN CONCAT(N'Line ', l.[LineNumber], N': item with id ', l.[ItemId], N' was not found.')
                WHEN i.[IsActive] = 0  THEN CONCAT(N'Line ', l.[LineNumber], N': item ''', i.[Code], N''' is inactive and cannot be used in a new document.')
                WHEN l.[Quantity] <= 0 THEN CONCAT(N'Line ', l.[LineNumber], N': quantity must be greater than zero.')
            END
        FROM @Lines l
        LEFT JOIN [dbo].[Items] i ON i.[Id] = l.[ItemId]
        WHERE i.[Id] IS NULL OR i.[IsActive] = 0 OR l.[Quantity] <= 0
        ORDER BY l.[LineNumber];

        IF @ValidationErr IS NOT NULL
            THROW 50001, @ValidationErr, 1;

        -- 3. Lock WarehouseStocks rows in deterministic ItemId order (prevents concurrent negative stock & deadlocks)
        CREATE TABLE #LockedStock (
            [ItemId]          INT            PRIMARY KEY,
            [Quantity]        DECIMAL(18, 4) NOT NULL,
            [WeightedAvgRate] DECIMAL(18, 4) NOT NULL,
            [TotalValue]      DECIMAL(18, 4) NOT NULL
        );

        DECLARE @LockItemId INT;
        DECLARE lock_cur CURSOR LOCAL FAST_FORWARD FOR
            SELECT DISTINCT [ItemId] FROM @Lines ORDER BY [ItemId];

        OPEN lock_cur;
        FETCH NEXT FROM lock_cur INTO @LockItemId;
        WHILE @@FETCH_STATUS = 0
        BEGIN
            INSERT INTO #LockedStock ([ItemId], [Quantity], [WeightedAvgRate], [TotalValue])
            SELECT [ItemId], [Quantity], [WeightedAvgRate], [TotalValue]
            FROM [dbo].[WarehouseStocks] WITH (UPDLOCK, HOLDLOCK)
            WHERE [WarehouseId] = @WarehouseId AND [ItemId] = @LockItemId;

            IF @@ROWCOUNT = 0
            BEGIN
                INSERT INTO #LockedStock ([ItemId], [Quantity], [WeightedAvgRate], [TotalValue])
                VALUES (@LockItemId, 0, 0, 0);
            END

            FETCH NEXT FROM lock_cur INTO @LockItemId;
        END
        CLOSE lock_cur;
        DEALLOCATE lock_cur;

        -- 4. Validate stock availability & compute issue valuation line-by-line
        CREATE TABLE #ComputedLines (
            [LineNumber] INT            NOT NULL,
            [ItemId]     INT            NOT NULL,
            [Quantity]   DECIMAL(18, 4) NOT NULL,
            [Rate]       DECIMAL(18, 4) NOT NULL,
            [LineValue]  DECIMAL(18, 4) NOT NULL
        );

        DECLARE @LineNo INT, @ItemId INT, @ReqQty DECIMAL(18, 4), @AvailQty DECIMAL(18, 4),
                @AvgRate DECIMAL(18, 4), @CurVal DECIMAL(18, 4), @LineVal DECIMAL(18, 4), @ItemCode NVARCHAR(50);

        DECLARE line_cur CURSOR LOCAL FAST_FORWARD FOR
            SELECT l.[LineNumber], l.[ItemId], ROUND(l.[Quantity], 4), i.[Code]
            FROM @Lines l
            INNER JOIN [dbo].[Items] i ON i.[Id] = l.[ItemId]
            ORDER BY l.[LineNumber];

        OPEN line_cur;
        FETCH NEXT FROM line_cur INTO @LineNo, @ItemId, @ReqQty, @ItemCode;
        WHILE @@FETCH_STATUS = 0
        BEGIN
            SELECT @AvailQty = [Quantity], @AvgRate = [WeightedAvgRate], @CurVal = [TotalValue]
            FROM #LockedStock
            WHERE [ItemId] = @ItemId;

            IF @AvailQty < @ReqQty
            BEGIN
                DECLARE @StockErr NVARCHAR(400) = CONCAT(
                    N'Line ', @LineNo,
                    N': insufficient stock for item ', @ItemCode,
                    N'. Available ', CAST(CAST(@AvailQty AS FLOAT) AS NVARCHAR(40)),
                    N', requested ', CAST(CAST(@ReqQty AS FLOAT) AS NVARCHAR(40)), N'.'
                );
                CLOSE line_cur;
                DEALLOCATE line_cur;
                THROW 50001, @StockErr, 1;
            END

            IF @AvailQty = @ReqQty
            BEGIN
                SET @LineVal = @CurVal;
                UPDATE #LockedStock
                SET [Quantity] = 0, [TotalValue] = 0, [WeightedAvgRate] = 0
                WHERE [ItemId] = @ItemId;
            END
            ELSE
            BEGIN
                SET @LineVal = ROUND(@ReqQty * @AvgRate, 4);
                DECLARE @NewQty DECIMAL(18, 4) = @AvailQty - @ReqQty;
                DECLARE @NewVal DECIMAL(18, 4) = CASE WHEN @CurVal - @LineVal < 0 THEN 0 ELSE @CurVal - @LineVal END;

                UPDATE #LockedStock
                SET [Quantity]        = @NewQty,
                    [TotalValue]      = @NewVal,
                    [WeightedAvgRate] = CASE WHEN @NewQty > 0 THEN ROUND(@NewVal / @NewQty, 4) ELSE 0 END
                WHERE [ItemId] = @ItemId;
            END

            INSERT INTO #ComputedLines ([LineNumber], [ItemId], [Quantity], [Rate], [LineValue])
            VALUES (@LineNo, @ItemId, @ReqQty, @AvgRate, @LineVal);

            FETCH NEXT FROM line_cur INTO @LineNo, @ItemId, @ReqQty, @ItemCode;
        END
        CLOSE line_cur;
        DEALLOCATE line_cur;

        -- 5. Atomically generate unique DocumentNo (ISS-000001)
        DECLARE @NextNum INT;
        UPDATE [dbo].[DocumentSequences]
        SET @NextNum = [LastNumber] = [LastNumber] + 1
        WHERE [DocumentType] = N'ISS';

        DECLARE @DocumentNo NVARCHAR(30) = CONCAT(N'ISS-', RIGHT(REPLICATE(N'0', 6) + CAST(@NextNum AS NVARCHAR(10)), 6));

        -- 6. Insert Header & Lines
        INSERT INTO [dbo].[StockTransactions] ([DocumentNo], [DocumentType], [TransactionDate], [WarehouseId], [Remarks], [IsCancelled], [CreatedAt])
        VALUES (@DocumentNo, N'ISS', @TransactionDate, @WarehouseId, NULLIF(LTRIM(RTRIM(@Remarks)), N''), 0, SYSUTCDATETIME());

        DECLARE @TransactionId INT = SCOPE_IDENTITY();

        INSERT INTO [dbo].[StockTransactionLines] ([StockTransactionId], [LineNumber], [ItemId], [Quantity], [Rate], [LineValue])
        SELECT @TransactionId, [LineNumber], [ItemId], [Quantity], [Rate], [LineValue]
        FROM #ComputedLines
        ORDER BY [LineNumber];

        -- 7. Persist WarehouseStocks
        UPDATE ws
        SET ws.[Quantity]        = ls.[Quantity],
            ws.[WeightedAvgRate] = ls.[WeightedAvgRate],
            ws.[TotalValue]      = ls.[TotalValue],
            ws.[UpdatedAt]       = SYSUTCDATETIME()
        FROM [dbo].[WarehouseStocks] ws
        INNER JOIN #LockedStock ls ON ls.[ItemId] = ws.[ItemId]
        WHERE ws.[WarehouseId] = @WarehouseId;

        COMMIT TRANSACTION;

        SELECT @TransactionId AS [TransactionId];
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

-- ============================================================================
-- Stored Procedure 3: usp_CancelStockTransaction
-- ============================================================================
CREATE PROCEDURE [dbo].[usp_CancelStockTransaction]
    @TransactionId INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @DocumentNo NVARCHAR(30), @DocumentType NVARCHAR(10), @WarehouseId INT, @IsCancelled BIT;
        SELECT @DocumentNo = [DocumentNo],
               @DocumentType = [DocumentType],
               @WarehouseId = [WarehouseId],
               @IsCancelled = [IsCancelled]
        FROM [dbo].[StockTransactions] WITH (UPDLOCK, HOLDLOCK)
        WHERE [Id] = @TransactionId;

        IF @DocumentNo IS NULL
        BEGIN
            DECLARE @NotFoundErr NVARCHAR(200) = CONCAT(N'Transaction with id ', @TransactionId, N' was not found.');
            THROW 50002, @NotFoundErr, 1;
        END

        IF @IsCancelled = 1
        BEGIN
            DECLARE @AlreadyErr NVARCHAR(200) = CONCAT(N'Document ', @DocumentNo, N' is already cancelled.');
            THROW 50001, @AlreadyErr, 1;
        END

        -- Lock WarehouseStocks rows in deterministic ItemId order
        CREATE TABLE #LockedStock (
            [ItemId]          INT            PRIMARY KEY,
            [Quantity]        DECIMAL(18, 4) NOT NULL,
            [WeightedAvgRate] DECIMAL(18, 4) NOT NULL,
            [TotalValue]      DECIMAL(18, 4) NOT NULL,
            [ExistsInDb]      BIT            NOT NULL
        );

        DECLARE @LockItemId INT;
        DECLARE lock_cur CURSOR LOCAL FAST_FORWARD FOR
            SELECT DISTINCT [ItemId]
            FROM [dbo].[StockTransactionLines]
            WHERE [StockTransactionId] = @TransactionId
            ORDER BY [ItemId];

        OPEN lock_cur;
        FETCH NEXT FROM lock_cur INTO @LockItemId;
        WHILE @@FETCH_STATUS = 0
        BEGIN
            INSERT INTO #LockedStock ([ItemId], [Quantity], [WeightedAvgRate], [TotalValue], [ExistsInDb])
            SELECT [ItemId], [Quantity], [WeightedAvgRate], [TotalValue], 1
            FROM [dbo].[WarehouseStocks] WITH (UPDLOCK, HOLDLOCK)
            WHERE [WarehouseId] = @WarehouseId AND [ItemId] = @LockItemId;

            IF @@ROWCOUNT = 0
            BEGIN
                INSERT INTO #LockedStock ([ItemId], [Quantity], [WeightedAvgRate], [TotalValue], [ExistsInDb])
                VALUES (@LockItemId, 0, 0, 0, 0);
            END

            FETCH NEXT FROM lock_cur INTO @LockItemId;
        END
        CLOSE lock_cur;
        DEALLOCATE lock_cur;

        DECLARE @LineNo INT, @ItemId INT, @LineQty DECIMAL(18, 4), @LineVal DECIMAL(18, 4), @ItemCode NVARCHAR(50);
        DECLARE line_cur CURSOR LOCAL FAST_FORWARD FOR
            SELECT l.[LineNumber], l.[ItemId], l.[Quantity], l.[LineValue], i.[Code]
            FROM [dbo].[StockTransactionLines] l
            INNER JOIN [dbo].[Items] i ON i.[Id] = l.[ItemId]
            WHERE l.[StockTransactionId] = @TransactionId
            ORDER BY l.[LineNumber];

        OPEN line_cur;
        FETCH NEXT FROM line_cur INTO @LineNo, @ItemId, @LineQty, @LineVal, @ItemCode;
        WHILE @@FETCH_STATUS = 0
        BEGIN
            IF @DocumentType = N'GRN'
            BEGIN
                DECLARE @AvailQty DECIMAL(18, 4), @CurVal DECIMAL(18, 4);
                SELECT @AvailQty = [Quantity], @CurVal = [TotalValue]
                FROM #LockedStock
                WHERE [ItemId] = @ItemId;

                IF @AvailQty < @LineQty
                BEGIN
                    DECLARE @CancelErr NVARCHAR(400) = CONCAT(
                        N'Line ', @LineNo,
                        N': cannot cancel ', @DocumentNo,
                        N' because stock for item ', @ItemCode,
                        N' would become negative. Available ', CAST(CAST(@AvailQty AS FLOAT) AS NVARCHAR(40)),
                        N', required to reverse ', CAST(CAST(@LineQty AS FLOAT) AS NVARCHAR(40)), N'.'
                    );
                    CLOSE line_cur;
                    DEALLOCATE line_cur;
                    THROW 50001, @CancelErr, 1;
                END

                IF @AvailQty = @LineQty
                BEGIN
                    UPDATE #LockedStock
                    SET [Quantity] = 0, [TotalValue] = 0, [WeightedAvgRate] = 0
                    WHERE [ItemId] = @ItemId;
                END
                ELSE
                BEGIN
                    DECLARE @NewQty DECIMAL(18, 4) = @AvailQty - @LineQty;
                    DECLARE @NewVal DECIMAL(18, 4) = CASE WHEN @CurVal - @LineVal < 0 THEN 0 ELSE @CurVal - @LineVal END;

                    UPDATE #LockedStock
                    SET [Quantity]        = @NewQty,
                        [TotalValue]      = @NewVal,
                        [WeightedAvgRate] = CASE WHEN @NewQty > 0 THEN ROUND(@NewVal / @NewQty, 4) ELSE 0 END
                    WHERE [ItemId] = @ItemId;
                END
            END
            ELSE IF @DocumentType = N'ISS'
            BEGIN
                UPDATE #LockedStock
                SET [Quantity]        = [Quantity] + @LineQty,
                    [TotalValue]      = [TotalValue] + @LineVal,
                    [WeightedAvgRate] = CASE
                                            WHEN ([Quantity] + @LineQty) > 0
                                            THEN ROUND(([TotalValue] + @LineVal) / ([Quantity] + @LineQty), 4)
                                            ELSE 0
                                        END
                WHERE [ItemId] = @ItemId;
            END

            FETCH NEXT FROM line_cur INTO @LineNo, @ItemId, @LineQty, @LineVal, @ItemCode;
        END
        CLOSE line_cur;
        DEALLOCATE line_cur;

        -- Persist WarehouseStocks
        UPDATE ws
        SET ws.[Quantity]        = ls.[Quantity],
            ws.[WeightedAvgRate] = ls.[WeightedAvgRate],
            ws.[TotalValue]      = ls.[TotalValue],
            ws.[UpdatedAt]       = SYSUTCDATETIME()
        FROM [dbo].[WarehouseStocks] ws
        INNER JOIN #LockedStock ls ON ls.[ItemId] = ws.[ItemId]
        WHERE ws.[WarehouseId] = @WarehouseId AND ls.[ExistsInDb] = 1;

        INSERT INTO [dbo].[WarehouseStocks] ([ItemId], [WarehouseId], [Quantity], [WeightedAvgRate], [TotalValue], [UpdatedAt])
        SELECT ls.[ItemId], @WarehouseId, ls.[Quantity], ls.[WeightedAvgRate], ls.[TotalValue], SYSUTCDATETIME()
        FROM #LockedStock ls
        WHERE ls.[ExistsInDb] = 0;

        UPDATE [dbo].[StockTransactions]
        SET [IsCancelled] = 1,
            [CancelledAt] = SYSUTCDATETIME()
        WHERE [Id] = @TransactionId;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

-- ============================================================================
-- Stored Procedure 4: usp_GetCurrentStockReport
-- ============================================================================
CREATE PROCEDURE [dbo].[usp_GetCurrentStockReport]
    @WarehouseId      INT = NULL,
    @ItemId           INT = NULL,
    @IncludeZeroStock BIT = 0
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        ws.[ItemId],
        i.[Code]            AS [ItemCode],
        i.[Name]            AS [ItemName],
        i.[UOM],
        ws.[WarehouseId],
        w.[Code]            AS [WarehouseCode],
        w.[Name]            AS [WarehouseName],
        ws.[Quantity],
        ws.[WeightedAvgRate] AS [AverageRate],
        ws.[TotalValue]     AS [Value]
    FROM [dbo].[WarehouseStocks] ws
    INNER JOIN [dbo].[Items] i      ON i.[Id] = ws.[ItemId]
    INNER JOIN [dbo].[Warehouses] w ON w.[Id] = ws.[WarehouseId]
    WHERE (@IncludeZeroStock = 1 OR ws.[Quantity] > 0)
      AND (@WarehouseId IS NULL OR ws.[WarehouseId] = @WarehouseId)
      AND (@ItemId IS NULL OR ws.[ItemId] = @ItemId)
    ORDER BY w.[Code], i.[Code];
END
GO

-- ============================================================================
-- Stored Procedure 5: usp_GetStockLedgerReport
-- ============================================================================
CREATE PROCEDURE [dbo].[usp_GetStockLedgerReport]
    @ItemId      INT,
    @WarehouseId INT,
    @FromDate    DATE,
    @ToDate      DATE
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FromStart   DATETIME2 = CAST(@FromDate AS DATETIME2);
    DECLARE @ToExclusive DATETIME2 = DATEADD(DAY, 1, CAST(@ToDate AS DATETIME2));

    DECLARE @OpeningBalance DECIMAL(18, 4);

    SELECT @OpeningBalance = ISNULL(SUM(
        CASE
            WHEN t.[DocumentType] = N'GRN' THEN l.[Quantity]
            WHEN t.[DocumentType] = N'ISS' THEN -l.[Quantity]
            ELSE 0
        END
    ), 0)
    FROM [dbo].[StockTransactionLines] l
    INNER JOIN [dbo].[StockTransactions] t ON t.[Id] = l.[StockTransactionId]
    WHERE t.[IsCancelled] = 0
      AND t.[WarehouseId] = @WarehouseId
      AND l.[ItemId] = @ItemId
      AND t.[TransactionDate] < @FromStart;

    -- Result Set 1: Opening Balance
    SELECT @OpeningBalance AS [OpeningBalance];

    -- Result Set 2: Ledger Movements with Running Balance
    WITH LedgerMovements AS (
        SELECT
            t.[TransactionDate] AS [Date],
            t.[DocumentNo],
            t.[DocumentType]    AS [Type],
            CASE WHEN t.[DocumentType] = N'GRN' THEN l.[Quantity] ELSE CAST(0 AS DECIMAL(18, 4)) END AS [InQty],
            CASE WHEN t.[DocumentType] = N'ISS' THEN l.[Quantity] ELSE CAST(0 AS DECIMAL(18, 4)) END AS [OutQty],
            l.[Rate],
            t.[Id] AS [TransactionId],
            l.[Id] AS [LineId]
        FROM [dbo].[StockTransactionLines] l
        INNER JOIN [dbo].[StockTransactions] t ON t.[Id] = l.[StockTransactionId]
        WHERE t.[IsCancelled] = 0
          AND t.[WarehouseId] = @WarehouseId
          AND l.[ItemId] = @ItemId
          AND t.[TransactionDate] >= @FromStart
          AND t.[TransactionDate] <  @ToExclusive
    )
    SELECT
        [Date],
        [DocumentNo],
        [Type],
        [InQty],
        [OutQty],
        [Rate],
        @OpeningBalance + SUM([InQty] - [OutQty]) OVER (
            ORDER BY [Date], [TransactionId], [LineId]
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS [RunningBalanceQty]
    FROM LedgerMovements
    ORDER BY [Date], [TransactionId], [LineId];
END
GO

-- ============================================================================
-- Master Stored Procedures: Items (CRUD + SP-side Pagination)
-- ============================================================================

CREATE PROCEDURE [dbo].[usp_ListItems]
    @Search   NVARCHAR(200) = NULL,
    @IsActive BIT           = NULL,
    @Page     INT           = 1,
    @PageSize INT           = 20
AS
BEGIN
    SET NOCOUNT ON;

    IF @Page < 1 SET @Page = 1;
    IF @PageSize < 1 SET @PageSize = 1;
    IF @PageSize > 100 SET @PageSize = 100;

    DECLARE @Term NVARCHAR(200) = NULLIF(LTRIM(RTRIM(@Search)), N'');

    -- Result Set 1: Total matching count
    SELECT COUNT(1) AS [TotalCount]
    FROM [dbo].[Items]
    WHERE (@IsActive IS NULL OR [IsActive] = @IsActive)
      AND (@Term IS NULL OR [Code] LIKE N'%' + @Term + N'%' OR [Name] LIKE N'%' + @Term + N'%');

    -- Result Set 2: Paged rows
    SELECT
        [Id],
        [Code],
        [Name],
        [UOM],
        [IsActive],
        [CreatedAt],
        [UpdatedAt]
    FROM [dbo].[Items]
    WHERE (@IsActive IS NULL OR [IsActive] = @IsActive)
      AND (@Term IS NULL OR [Code] LIKE N'%' + @Term + N'%' OR [Name] LIKE N'%' + @Term + N'%')
    ORDER BY [Code]
    OFFSET (@Page - 1) * @PageSize ROWS
    FETCH NEXT @PageSize ROWS ONLY;
END
GO

CREATE PROCEDURE [dbo].[usp_GetItemById]
    @Id INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        [Id],
        [Code],
        [Name],
        [UOM],
        [IsActive],
        [CreatedAt],
        [UpdatedAt]
    FROM [dbo].[Items]
    WHERE [Id] = @Id;
END
GO

CREATE PROCEDURE [dbo].[usp_CreateItem]
    @Code     NVARCHAR(50),
    @Name     NVARCHAR(200),
    @UOM      NVARCHAR(20),
    @IsActive BIT = 1
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @NormCode NVARCHAR(50)  = UPPER(LTRIM(RTRIM(@Code)));
    DECLARE @NormName NVARCHAR(200) = LTRIM(RTRIM(@Name));
    DECLARE @NormUOM  NVARCHAR(20)  = UPPER(LTRIM(RTRIM(@UOM)));

    IF EXISTS (SELECT 1 FROM [dbo].[Items] WHERE [Code] = @NormCode)
    BEGIN
        DECLARE @DupErr NVARCHAR(200) = CONCAT(N'Item with code ''', @NormCode, N''' already exists.');
        THROW 50001, @DupErr, 1;
    END

    INSERT INTO [dbo].[Items] ([Code], [Name], [UOM], [IsActive], [CreatedAt])
    VALUES (@NormCode, @NormName, @NormUOM, @IsActive, SYSUTCDATETIME());

    DECLARE @NewId INT = SCOPE_IDENTITY();
    EXEC [dbo].[usp_GetItemById] @Id = @NewId;
END
GO

CREATE PROCEDURE [dbo].[usp_UpdateItem]
    @Id       INT,
    @Code     NVARCHAR(50),
    @Name     NVARCHAR(200),
    @UOM      NVARCHAR(20),
    @IsActive BIT
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM [dbo].[Items] WHERE [Id] = @Id)
    BEGIN
        DECLARE @NotFoundErr NVARCHAR(200) = CONCAT(N'Item with id ', @Id, N' was not found.');
        THROW 50002, @NotFoundErr, 1;
    END

    DECLARE @NormCode NVARCHAR(50)  = UPPER(LTRIM(RTRIM(@Code)));
    DECLARE @NormName NVARCHAR(200) = LTRIM(RTRIM(@Name));
    DECLARE @NormUOM  NVARCHAR(20)  = UPPER(LTRIM(RTRIM(@UOM)));

    IF EXISTS (SELECT 1 FROM [dbo].[Items] WHERE [Code] = @NormCode AND [Id] <> @Id)
    BEGIN
        DECLARE @DupErr NVARCHAR(200) = CONCAT(N'Item with code ''', @NormCode, N''' already exists.');
        THROW 50001, @DupErr, 1;
    END

    UPDATE [dbo].[Items]
    SET [Code]      = @NormCode,
        [Name]      = @NormName,
        [UOM]       = @NormUOM,
        [IsActive]  = @IsActive,
        [UpdatedAt] = SYSUTCDATETIME()
    WHERE [Id] = @Id;

    EXEC [dbo].[usp_GetItemById] @Id = @Id;
END
GO

-- ============================================================================
-- Master Stored Procedures: Warehouses (CRUD + SP-side Pagination)
-- ============================================================================

CREATE PROCEDURE [dbo].[usp_ListWarehouses]
    @Search   NVARCHAR(200) = NULL,
    @IsActive BIT           = NULL,
    @Page     INT           = 1,
    @PageSize INT           = 20
AS
BEGIN
    SET NOCOUNT ON;

    IF @Page < 1 SET @Page = 1;
    IF @PageSize < 1 SET @PageSize = 1;
    IF @PageSize > 100 SET @PageSize = 100;

    DECLARE @Term NVARCHAR(200) = NULLIF(LTRIM(RTRIM(@Search)), N'');

    -- Result Set 1: Total matching count
    SELECT COUNT(1) AS [TotalCount]
    FROM [dbo].[Warehouses]
    WHERE (@IsActive IS NULL OR [IsActive] = @IsActive)
      AND (@Term IS NULL OR [Code] LIKE N'%' + @Term + N'%' OR [Name] LIKE N'%' + @Term + N'%');

    -- Result Set 2: Paged rows
    SELECT
        [Id],
        [Code],
        [Name],
        [IsActive],
        [CreatedAt],
        [UpdatedAt]
    FROM [dbo].[Warehouses]
    WHERE (@IsActive IS NULL OR [IsActive] = @IsActive)
      AND (@Term IS NULL OR [Code] LIKE N'%' + @Term + N'%' OR [Name] LIKE N'%' + @Term + N'%')
    ORDER BY [Code]
    OFFSET (@Page - 1) * @PageSize ROWS
    FETCH NEXT @PageSize ROWS ONLY;
END
GO

CREATE PROCEDURE [dbo].[usp_GetWarehouseById]
    @Id INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        [Id],
        [Code],
        [Name],
        [IsActive],
        [CreatedAt],
        [UpdatedAt]
    FROM [dbo].[Warehouses]
    WHERE [Id] = @Id;
END
GO

CREATE PROCEDURE [dbo].[usp_CreateWarehouse]
    @Code     NVARCHAR(50),
    @Name     NVARCHAR(200),
    @IsActive BIT = 1
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @NormCode NVARCHAR(50)  = UPPER(LTRIM(RTRIM(@Code)));
    DECLARE @NormName NVARCHAR(200) = LTRIM(RTRIM(@Name));

    IF EXISTS (SELECT 1 FROM [dbo].[Warehouses] WHERE [Code] = @NormCode)
    BEGIN
        DECLARE @DupErr NVARCHAR(200) = CONCAT(N'Warehouse with code ''', @NormCode, N''' already exists.');
        THROW 50001, @DupErr, 1;
    END

    INSERT INTO [dbo].[Warehouses] ([Code], [Name], [IsActive], [CreatedAt])
    VALUES (@NormCode, @NormName, @IsActive, SYSUTCDATETIME());

    DECLARE @NewId INT = SCOPE_IDENTITY();
    EXEC [dbo].[usp_GetWarehouseById] @Id = @NewId;
END
GO

CREATE PROCEDURE [dbo].[usp_UpdateWarehouse]
    @Id       INT,
    @Code     NVARCHAR(50),
    @Name     NVARCHAR(200),
    @IsActive BIT
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM [dbo].[Warehouses] WHERE [Id] = @Id)
    BEGIN
        DECLARE @NotFoundErr NVARCHAR(200) = CONCAT(N'Warehouse with id ', @Id, N' was not found.');
        THROW 50002, @NotFoundErr, 1;
    END

    DECLARE @NormCode NVARCHAR(50)  = UPPER(LTRIM(RTRIM(@Code)));
    DECLARE @NormName NVARCHAR(200) = LTRIM(RTRIM(@Name));

    IF EXISTS (SELECT 1 FROM [dbo].[Warehouses] WHERE [Code] = @NormCode AND [Id] <> @Id)
    BEGIN
        DECLARE @DupErr NVARCHAR(200) = CONCAT(N'Warehouse with code ''', @NormCode, N''' already exists.');
        THROW 50001, @DupErr, 1;
    END

    UPDATE [dbo].[Warehouses]
    SET [Code]      = @NormCode,
        [Name]      = @NormName,
        [IsActive]  = @IsActive,
        [UpdatedAt] = SYSUTCDATETIME()
    WHERE [Id] = @Id;

    EXEC [dbo].[usp_GetWarehouseById] @Id = @Id;
END
GO
