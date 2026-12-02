namespace InventoryApi.Models.DTOs;

public class PagedResult<T>
{
    public IReadOnlyList<T> Items { get; set; } = Array.Empty<T>();
    public int TotalCount { get; set; }
    public int Page { get; set; }
    public int PageSize { get; set; }
    public int TotalPages => PageSize > 0 ? (int)Math.Ceiling((double)TotalCount / PageSize) : 0;
}

public class ApiErrorResponse
{
    public string Message { get; set; } = string.Empty;
    public IReadOnlyList<string>? Errors { get; set; }
}
