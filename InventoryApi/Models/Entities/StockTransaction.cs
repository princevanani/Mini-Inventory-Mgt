namespace InventoryApi.Models.Entities;

public static class DocumentTypes
{
    public const string Receipt = "GRN";
    public const string Issue = "ISS";
}

public class StockTransaction
{
    public int Id { get; set; }
    public string DocumentNo { get; set; } = string.Empty;
    public string DocumentType { get; set; } = string.Empty; // "GRN" or "ISS"
    public DateTime TransactionDate { get; set; }
    public int WarehouseId { get; set; }
    public string? Remarks { get; set; }
    public bool IsCancelled { get; set; }
    public DateTime? CancelledAt { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public Warehouse Warehouse { get; set; } = null!;
    public ICollection<StockTransactionLine> Lines { get; set; } = new List<StockTransactionLine>();
}
