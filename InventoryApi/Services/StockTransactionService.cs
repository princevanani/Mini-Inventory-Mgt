using System.Data;
using InventoryApi.Data;
using InventoryApi.Models.DTOs;
using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;

namespace InventoryApi.Services;

public class StockTransactionService
{
    private readonly InventoryDbContext _db;
    private readonly string _connectionString;

    public StockTransactionService(InventoryDbContext db, IConfiguration configuration)
    {
        _db = db;
        _connectionString = configuration.GetConnectionString("DefaultConnection")
            ?? throw new InvalidOperationException("Connection string 'DefaultConnection' is not configured.");
    }

    public async Task<StockTransactionResponse> CreateReceiptAsync(
        CreateStockReceiptRequest request,
        CancellationToken ct = default)
    {
        if (request.Lines is null || request.Lines.Count == 0)
            throw new BusinessValidationException("At least one line is required.");

        var table = new DataTable();
        table.Columns.Add("LineNumber", typeof(int));
        table.Columns.Add("ItemId", typeof(int));
        table.Columns.Add("Quantity", typeof(decimal));
        table.Columns.Add("Rate", typeof(decimal));

        for (int i = 0; i < request.Lines.Count; i++)
        {
            var line = request.Lines[i];
            table.Rows.Add(i + 1, line.ItemId, line.Quantity, line.Rate);
        }

        int transactionId;
        await using (var conn = new SqlConnection(_connectionString))
        {
            await conn.OpenAsync(ct);
            await using var cmd = new SqlCommand("dbo.usp_CreateStockReceipt", conn)
            {
                CommandType = CommandType.StoredProcedure
            };

            cmd.Parameters.Add(new SqlParameter("@TransactionDate", SqlDbType.DateTime2) { Value = request.Date });
            cmd.Parameters.Add(new SqlParameter("@WarehouseId", SqlDbType.Int) { Value = request.WarehouseId });
            cmd.Parameters.Add(new SqlParameter("@Remarks", SqlDbType.NVarChar, 500)
            {
                Value = string.IsNullOrWhiteSpace(request.Remarks) ? DBNull.Value : request.Remarks.Trim()
            });
            cmd.Parameters.Add(new SqlParameter("@Lines", SqlDbType.Structured)
            {
                TypeName = "dbo.StockReceiptLineType",
                Value = table
            });

            try
            {
                var result = await cmd.ExecuteScalarAsync(ct);
                transactionId = Convert.ToInt32(result);
            }
            catch (SqlException ex) when (ex.Number == 50001)
            {
                throw new BusinessValidationException(ex.Message);
            }
        }

        return await GetByIdAsync(transactionId, ct)
            ?? throw new InvalidOperationException("Created transaction could not be reloaded.");
    }

    public async Task<StockTransactionResponse> CreateIssueAsync(
        CreateStockIssueRequest request,
        CancellationToken ct = default)
    {
        if (request.Lines is null || request.Lines.Count == 0)
            throw new BusinessValidationException("At least one line is required.");

        var table = new DataTable();
        table.Columns.Add("LineNumber", typeof(int));
        table.Columns.Add("ItemId", typeof(int));
        table.Columns.Add("Quantity", typeof(decimal));

        for (int i = 0; i < request.Lines.Count; i++)
        {
            var line = request.Lines[i];
            table.Rows.Add(i + 1, line.ItemId, line.Quantity);
        }

        int transactionId;
        await using (var conn = new SqlConnection(_connectionString))
        {
            await conn.OpenAsync(ct);
            await using var cmd = new SqlCommand("dbo.usp_CreateStockIssue", conn)
            {
                CommandType = CommandType.StoredProcedure
            };

            cmd.Parameters.Add(new SqlParameter("@TransactionDate", SqlDbType.DateTime2) { Value = request.Date });
            cmd.Parameters.Add(new SqlParameter("@WarehouseId", SqlDbType.Int) { Value = request.WarehouseId });
            cmd.Parameters.Add(new SqlParameter("@Remarks", SqlDbType.NVarChar, 500)
            {
                Value = string.IsNullOrWhiteSpace(request.Remarks) ? DBNull.Value : request.Remarks.Trim()
            });
            cmd.Parameters.Add(new SqlParameter("@Lines", SqlDbType.Structured)
            {
                TypeName = "dbo.StockIssueLineType",
                Value = table
            });

            try
            {
                var result = await cmd.ExecuteScalarAsync(ct);
                transactionId = Convert.ToInt32(result);
            }
            catch (SqlException ex) when (ex.Number == 50001)
            {
                throw new BusinessValidationException(ex.Message);
            }
        }

        return await GetByIdAsync(transactionId, ct)
            ?? throw new InvalidOperationException("Created transaction could not be reloaded.");
    }

    public async Task<StockTransactionResponse> CancelAsync(int transactionId, CancellationToken ct = default)
    {
        await using (var conn = new SqlConnection(_connectionString))
        {
            await conn.OpenAsync(ct);
            await using var cmd = new SqlCommand("dbo.usp_CancelStockTransaction", conn)
            {
                CommandType = CommandType.StoredProcedure
            };

            cmd.Parameters.Add(new SqlParameter("@TransactionId", SqlDbType.Int) { Value = transactionId });

            try
            {
                await cmd.ExecuteNonQueryAsync(ct);
            }
            catch (SqlException ex) when (ex.Number == 50002)
            {
                throw new KeyNotFoundException(ex.Message);
            }
            catch (SqlException ex) when (ex.Number == 50001)
            {
                throw new BusinessValidationException(ex.Message);
            }
        }

        return await GetByIdAsync(transactionId, ct)
            ?? throw new InvalidOperationException("Cancelled transaction could not be reloaded.");
    }

    public async Task<StockTransactionResponse?> GetByIdAsync(int id, CancellationToken ct = default)
    {
        return await _db.StockTransactions
            .AsNoTracking()
            .Where(t => t.Id == id)
            .Select(t => new StockTransactionResponse
            {
                Id = t.Id,
                DocumentNo = t.DocumentNo,
                DocumentType = t.DocumentType,
                Date = t.TransactionDate,
                WarehouseId = t.WarehouseId,
                WarehouseCode = t.Warehouse.Code,
                WarehouseName = t.Warehouse.Name,
                Remarks = t.Remarks,
                IsCancelled = t.IsCancelled,
                CancelledAt = t.CancelledAt,
                CreatedAt = t.CreatedAt,
                Lines = t.Lines
                    .OrderBy(l => l.LineNumber)
                    .Select(l => new StockTransactionLineResponse
                    {
                        Id = l.Id,
                        LineNumber = l.LineNumber,
                        ItemId = l.ItemId,
                        ItemCode = l.Item.Code,
                        ItemName = l.Item.Name,
                        UOM = l.Item.UOM,
                        Quantity = l.Quantity,
                        Rate = l.Rate,
                        LineValue = l.LineValue
                    })
                    .ToList()
            })
            .FirstOrDefaultAsync(ct);
    }
}
