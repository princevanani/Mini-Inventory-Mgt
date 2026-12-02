using System.ComponentModel.DataAnnotations;

namespace InventoryApi.Models.DTOs;

public class CreateStockReceiptRequest
{
    [Required]
    public DateTime Date { get; set; }

    [Range(1, int.MaxValue, ErrorMessage = "WarehouseId must be a valid positive id.")]
    public int WarehouseId { get; set; }

    [MaxLength(500)]
    public string? Remarks { get; set; }

    [Required, MinLength(1, ErrorMessage = "At least one line is required.")]
    public List<StockReceiptLineRequest> Lines { get; set; } = new();
}

public class StockReceiptLineRequest
{
    public int ItemId { get; set; }
    public decimal Quantity { get; set; }
    public decimal Rate { get; set; }
}

public class CreateStockIssueRequest
{
    [Required]
    public DateTime Date { get; set; }

    [Range(1, int.MaxValue, ErrorMessage = "WarehouseId must be a valid positive id.")]
    public int WarehouseId { get; set; }

    [MaxLength(500)]
    public string? Remarks { get; set; }

    [Required, MinLength(1, ErrorMessage = "At least one line is required.")]
    public List<StockIssueLineRequest> Lines { get; set; } = new();
}

public class StockIssueLineRequest
{
    public int ItemId { get; set; }
    public decimal Quantity { get; set; }
}

public class StockTransactionResponse
{
    public int Id { get; set; }
    public string DocumentNo { get; set; } = string.Empty;
    public string DocumentType { get; set; } = string.Empty;
    public DateTime Date { get; set; }
    public int WarehouseId { get; set; }
    public string WarehouseCode { get; set; } = string.Empty;
    public string WarehouseName { get; set; } = string.Empty;
    public string? Remarks { get; set; }
    public bool IsCancelled { get; set; }
    public DateTime? CancelledAt { get; set; }
    public DateTime CreatedAt { get; set; }
    public List<StockTransactionLineResponse> Lines { get; set; } = new();
}

public class StockTransactionLineResponse
{
    public int Id { get; set; }
    public int LineNumber { get; set; }
    public int ItemId { get; set; }
    public string ItemCode { get; set; } = string.Empty;
    public string ItemName { get; set; } = string.Empty;
    public string UOM { get; set; } = string.Empty;
    public decimal Quantity { get; set; }
    public decimal Rate { get; set; }
    public decimal LineValue { get; set; }
}
