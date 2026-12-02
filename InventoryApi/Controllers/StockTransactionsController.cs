using InventoryApi.Data;
using InventoryApi.Models.DTOs;
using InventoryApi.Services;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace InventoryApi.Controllers;

[ApiController]
[Route("api/transactions")]
public class StockTransactionsController : ControllerBase
{
    private readonly InventoryDbContext _db;
    private readonly StockTransactionService _service;

    public StockTransactionsController(InventoryDbContext db, StockTransactionService service)
    {
        _db = db;
        _service = service;
    }

    [HttpGet]
    public async Task<ActionResult<PagedResult<StockTransactionResponse>>> List(
        [FromQuery] string? documentType,
        [FromQuery] int? warehouseId,
        [FromQuery] bool includeCancelled = true,
        [FromQuery] int page = 1,
        [FromQuery] int pageSize = 20,
        CancellationToken ct = default)
    {
        page = Math.Max(1, page);
        pageSize = Math.Clamp(pageSize, 1, 100);

        var query = _db.StockTransactions.AsNoTracking().AsQueryable();

        if (!string.IsNullOrWhiteSpace(documentType))
        {
            var type = documentType.Trim().ToUpperInvariant();
            query = query.Where(t => t.DocumentType == type);
        }

        if (warehouseId.HasValue)
            query = query.Where(t => t.WarehouseId == warehouseId.Value);

        if (!includeCancelled)
            query = query.Where(t => !t.IsCancelled);

        var totalCount = await query.CountAsync(ct);

        var items = await query
            .OrderByDescending(t => t.TransactionDate)
            .ThenByDescending(t => t.Id)
            .Skip((page - 1) * pageSize)
            .Take(pageSize)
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
            .ToListAsync(ct);

        return Ok(new PagedResult<StockTransactionResponse>
        {
            Items = items,
            TotalCount = totalCount,
            Page = page,
            PageSize = pageSize
        });
    }

    [HttpGet("{id:int}")]
    public async Task<ActionResult<StockTransactionResponse>> GetById(int id, CancellationToken ct = default)
    {
        var tx = await _service.GetByIdAsync(id, ct);
        if (tx is null)
            return NotFound(new ApiErrorResponse { Message = $"Transaction with id {id} was not found." });

        return Ok(tx);
    }

    [HttpPost("receipts")]
    public async Task<ActionResult<StockTransactionResponse>> CreateReceipt(
        [FromBody] CreateStockReceiptRequest request,
        CancellationToken ct = default)
    {
        try
        {
            var created = await _service.CreateReceiptAsync(request, ct);
            return CreatedAtAction(nameof(GetById), new { id = created.Id }, created);
        }
        catch (BusinessValidationException ex)
        {
            return BadRequest(new ApiErrorResponse { Message = ex.Message, Errors = ex.Errors });
        }
    }

    [HttpPost("issues")]
    public async Task<ActionResult<StockTransactionResponse>> CreateIssue(
        [FromBody] CreateStockIssueRequest request,
        CancellationToken ct = default)
    {
        try
        {
            var created = await _service.CreateIssueAsync(request, ct);
            return CreatedAtAction(nameof(GetById), new { id = created.Id }, created);
        }
        catch (BusinessValidationException ex)
        {
            return BadRequest(new ApiErrorResponse { Message = ex.Message, Errors = ex.Errors });
        }
    }

    [HttpPost("{id:int}/cancel")]
    public async Task<ActionResult<StockTransactionResponse>> Cancel(int id, CancellationToken ct = default)
    {
        try
        {
            var cancelled = await _service.CancelAsync(id, ct);
            return Ok(cancelled);
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new ApiErrorResponse { Message = ex.Message });
        }
        catch (BusinessValidationException ex)
        {
            return BadRequest(new ApiErrorResponse { Message = ex.Message, Errors = ex.Errors });
        }
    }
}
