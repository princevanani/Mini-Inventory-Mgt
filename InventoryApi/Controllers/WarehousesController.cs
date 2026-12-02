using System.Data;
using Dapper;
using InventoryApi.Models.DTOs;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;

namespace InventoryApi.Controllers;

[ApiController]
[Route("api/[controller]")]
public class WarehousesController : ControllerBase
{
    private readonly string _connectionString;

    public WarehousesController(IConfiguration configuration)
    {
        _connectionString = configuration.GetConnectionString("DefaultConnection")
            ?? throw new InvalidOperationException("Connection string 'DefaultConnection' is not configured.");
    }

    [HttpGet]
    public async Task<ActionResult<PagedResult<WarehouseResponse>>> List(
        [FromQuery] string? search,
        [FromQuery] bool? isActive,
        [FromQuery] int page = 1,
        [FromQuery] int pageSize = 20,
        CancellationToken ct = default)
    {
        page = Math.Max(1, page);
        pageSize = Math.Clamp(pageSize, 1, 100);

        await using var conn = new SqlConnection(_connectionString);
        await conn.OpenAsync(ct);

        await using var multi = await conn.QueryMultipleAsync(
            new CommandDefinition(
                "dbo.usp_ListWarehouses",
                new
                {
                    Search = search,
                    IsActive = isActive,
                    Page = page,
                    PageSize = pageSize
                },
                commandType: CommandType.StoredProcedure,
                cancellationToken: ct));

        var totalCount = await multi.ReadSingleAsync<int>();
        var items = (await multi.ReadAsync<WarehouseResponse>()).ToList();

        return Ok(new PagedResult<WarehouseResponse>
        {
            Items = items,
            TotalCount = totalCount,
            Page = page,
            PageSize = pageSize
        });
    }

    [HttpGet("{id:int}")]
    public async Task<ActionResult<WarehouseResponse>> GetById(int id, CancellationToken ct = default)
    {
        await using var conn = new SqlConnection(_connectionString);
        await conn.OpenAsync(ct);

        var warehouse = await conn.QueryFirstOrDefaultAsync<WarehouseResponse>(
            new CommandDefinition(
                "dbo.usp_GetWarehouseById",
                new { Id = id },
                commandType: CommandType.StoredProcedure,
                cancellationToken: ct));

        if (warehouse is null)
            return NotFound(new ApiErrorResponse { Message = $"Warehouse with id {id} was not found." });

        return Ok(warehouse);
    }

    [HttpPost]
    public async Task<ActionResult<WarehouseResponse>> Create(
        [FromBody] CreateWarehouseRequest request,
        CancellationToken ct = default)
    {
        await using var conn = new SqlConnection(_connectionString);
        await conn.OpenAsync(ct);

        try
        {
            var created = await conn.QuerySingleAsync<WarehouseResponse>(
                new CommandDefinition(
                    "dbo.usp_CreateWarehouse",
                    new
                    {
                        request.Code,
                        request.Name,
                        request.IsActive
                    },
                    commandType: CommandType.StoredProcedure,
                    cancellationToken: ct));

            return CreatedAtAction(nameof(GetById), new { id = created.Id }, created);
        }
        catch (SqlException ex) when (ex.Number == 50001)
        {
            return BadRequest(new ApiErrorResponse { Message = ex.Message });
        }
    }

    [HttpPut("{id:int}")]
    public async Task<ActionResult<WarehouseResponse>> Update(
        int id,
        [FromBody] UpdateWarehouseRequest request,
        CancellationToken ct = default)
    {
        await using var conn = new SqlConnection(_connectionString);
        await conn.OpenAsync(ct);

        try
        {
            var updated = await conn.QuerySingleAsync<WarehouseResponse>(
                new CommandDefinition(
                    "dbo.usp_UpdateWarehouse",
                    new
                    {
                        Id = id,
                        request.Code,
                        request.Name,
                        request.IsActive
                    },
                    commandType: CommandType.StoredProcedure,
                    cancellationToken: ct));

            return Ok(updated);
        }
        catch (SqlException ex) when (ex.Number == 50002)
        {
            return NotFound(new ApiErrorResponse { Message = ex.Message });
        }
        catch (SqlException ex) when (ex.Number == 50001)
        {
            return BadRequest(new ApiErrorResponse { Message = ex.Message });
        }
    }
}
