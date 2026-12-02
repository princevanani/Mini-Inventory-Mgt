using InventoryApi.Models.DTOs;
using InventoryApi.Services;
using Microsoft.AspNetCore.Mvc;

namespace InventoryApi.Controllers;

[ApiController]
[Route("api/[controller]")]
public class ReportsController : ControllerBase
{
    private readonly ReportService _reportService;

    public ReportsController(ReportService reportService)
    {
        _reportService = reportService;
    }

    [HttpGet("current-stock")]
    public async Task<ActionResult<CurrentStockReportResponse>> GetCurrentStock(
        [FromQuery] int? warehouseId,
        [FromQuery] int? itemId,
        [FromQuery] bool includeZeroStock = false,
        CancellationToken ct = default)
    {
        var report = await _reportService.GetCurrentStockAsync(warehouseId, itemId, includeZeroStock, ct);
        return Ok(report);
    }

    [HttpGet("stock-ledger")]
    public async Task<ActionResult<StockLedgerReportResponse>> GetStockLedger(
        [FromQuery] int itemId,
        [FromQuery] int warehouseId,
        [FromQuery] DateTime fromDate,
        [FromQuery] DateTime toDate,
        CancellationToken ct = default)
    {
        if (itemId <= 0 || warehouseId <= 0)
        {
            return BadRequest(new ApiErrorResponse
            {
                Message = "Valid itemId and warehouseId query parameters are required."
            });
        }

        try
        {
            var report = await _reportService.GetStockLedgerAsync(itemId, warehouseId, fromDate, toDate, ct);
            return Ok(report);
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
