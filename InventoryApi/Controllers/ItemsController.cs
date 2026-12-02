using System.Data;
using Dapper;
using InventoryApi.Models.DTOs;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;

namespace InventoryApi.Controllers;

[ApiController]
[Route("api/[controller]")]
public class ItemsController : ControllerBase
{
    private readonly string _connectionString;

    public ItemsController(IConfiguration configuration)
    {
        _connectionString = configuration.GetConnectionString("DefaultConnection")
            ?? throw new InvalidOperationException("Connection string 'DefaultConnection' is not configured.");
    }

    [HttpGet]
    public async Task<ActionResult<PagedResult<ItemResponse>>> List(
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
                "dbo.usp_ListItems",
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
        var items = (await multi.ReadAsync<ItemResponse>()).ToList();

        return Ok(new PagedResult<ItemResponse>
        {
            Items = items,
            TotalCount = totalCount,
            Page = page,
            PageSize = pageSize
        });
    }

    [HttpGet("{id:int}")]
    public async Task<ActionResult<ItemResponse>> GetById(int id, CancellationToken ct = default)
    {
        await using var conn = new SqlConnection(_connectionString);
        await conn.OpenAsync(ct);

        var item = await conn.QueryFirstOrDefaultAsync<ItemResponse>(
            new CommandDefinition(
                "dbo.usp_GetItemById",
                new { Id = id },
                commandType: CommandType.StoredProcedure,
                cancellationToken: ct));

        if (item is null)
            return NotFound(new ApiErrorResponse { Message = $"Item with id {id} was not found." });

        return Ok(item);
    }

    [HttpPost]
    public async Task<ActionResult<ItemResponse>> Create(
        [FromBody] CreateItemRequest request,
        CancellationToken ct = default)
    {
        await using var conn = new SqlConnection(_connectionString);
        await conn.OpenAsync(ct);

        try
        {
            var created = await conn.QuerySingleAsync<ItemResponse>(
                new CommandDefinition(
                    "dbo.usp_CreateItem",
                    new
                    {
                        request.Code,
                        request.Name,
                        request.UOM,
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
    public async Task<ActionResult<ItemResponse>> Update(
        int id,
        [FromBody] UpdateItemRequest request,
        CancellationToken ct = default)
    {
        await using var conn = new SqlConnection(_connectionString);
        await conn.OpenAsync(ct);

        try
        {
            var updated = await conn.QuerySingleAsync<ItemResponse>(
                new CommandDefinition(
                    "dbo.usp_UpdateItem",
                    new
                    {
                        Id = id,
                        request.Code,
                        request.Name,
                        request.UOM,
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
