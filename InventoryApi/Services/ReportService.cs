using System.Data;
using Dapper;
using InventoryApi.Data;
using InventoryApi.Models.DTOs;
using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;

namespace InventoryApi.Services;

public class ReportService
{
    private readonly InventoryDbContext _db;
    private readonly string _connectionString;

    public ReportService(InventoryDbContext db, IConfiguration configuration)
    {
        _db = db;
        _connectionString = configuration.GetConnectionString("DefaultConnection")
            ?? throw new InvalidOperationException("Connection string 'DefaultConnection' is not configured.");
    }

    public async Task<CurrentStockReportResponse> GetCurrentStockAsync(
        int? warehouseId,
        int? itemId,
        bool includeZeroStock = false,
        CancellationToken ct = default)
    {
        await using var conn = new SqlConnection(_connectionString);
        await conn.OpenAsync(ct);

        var rows = (await conn.QueryAsync<CurrentStockRowResponse>(
            new CommandDefinition(
                "dbo.usp_GetCurrentStockReport",
                new
                {
                    WarehouseId = warehouseId,
                    ItemId = itemId,
                    IncludeZeroStock = includeZeroStock
                },
                commandType: CommandType.StoredProcedure,
                cancellationToken: ct))).ToList();

        return new CurrentStockReportResponse
        {
            Items = rows,
            TotalValue = rows.Sum(r => r.Value)
        };
    }

    public async Task<StockLedgerReportResponse> GetStockLedgerAsync(
        int itemId,
        int warehouseId,
        DateTime fromDate,
        DateTime toDate,
        CancellationToken ct = default)
    {
        if (fromDate.Date > toDate.Date)
            throw new BusinessValidationException("fromDate cannot be later than toDate.");

        var item = await _db.Items
            .AsNoTracking()
            .FirstOrDefaultAsync(i => i.Id == itemId, ct);

        if (item is null)
            throw new KeyNotFoundException($"Item with id {itemId} was not found.");

        var warehouse = await _db.Warehouses
            .AsNoTracking()
            .FirstOrDefaultAsync(w => w.Id == warehouseId, ct);

        if (warehouse is null)
            throw new KeyNotFoundException($"Warehouse with id {warehouseId} was not found.");

        await using var conn = new SqlConnection(_connectionString);
        await conn.OpenAsync(ct);

        await using var multi = await conn.QueryMultipleAsync(
            new CommandDefinition(
                "dbo.usp_GetStockLedgerReport",
                new
                {
                    ItemId = itemId,
                    WarehouseId = warehouseId,
                    FromDate = fromDate.Date,
                    ToDate = toDate.Date
                },
                commandType: CommandType.StoredProcedure,
                cancellationToken: ct));

        var openingBalance = await multi.ReadSingleAsync<decimal>();
        var rows = (await multi.ReadAsync<StockLedgerRowResponse>()).ToList();
        var closingBalance = rows.Count > 0 ? rows[^1].RunningBalanceQty : openingBalance;

        return new StockLedgerReportResponse
        {
            ItemId = item.Id,
            ItemCode = item.Code,
            ItemName = item.Name,
            UOM = item.UOM,
            WarehouseId = warehouse.Id,
            WarehouseCode = warehouse.Code,
            WarehouseName = warehouse.Name,
            FromDate = fromDate.Date,
            ToDate = toDate.Date,
            OpeningBalance = openingBalance,
            Transactions = rows,
            ClosingBalance = closingBalance
        };
    }
}
