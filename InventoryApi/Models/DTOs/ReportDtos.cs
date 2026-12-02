namespace InventoryApi.Models.DTOs;

public class CurrentStockRowResponse
{
    public int ItemId { get; set; }
    public string ItemCode { get; set; } = string.Empty;
    public string ItemName { get; set; } = string.Empty;
    public string UOM { get; set; } = string.Empty;
    public int WarehouseId { get; set; }
    public string WarehouseCode { get; set; } = string.Empty;
    public string WarehouseName { get; set; } = string.Empty;
    public decimal Quantity { get; set; }
    public decimal AverageRate { get; set; }
    public decimal Value { get; set; }
}

public class CurrentStockReportResponse
{
    public IReadOnlyList<CurrentStockRowResponse> Items { get; set; } = Array.Empty<CurrentStockRowResponse>();
    public decimal TotalValue { get; set; }
}

public class StockLedgerRowResponse
{
    public DateTime Date { get; set; }
    public string DocumentNo { get; set; } = string.Empty;
    public string Type { get; set; } = string.Empty;
    public decimal InQty { get; set; }
    public decimal OutQty { get; set; }
    public decimal Rate { get; set; }
    public decimal RunningBalanceQty { get; set; }
}

public class StockLedgerReportResponse
{
    public int ItemId { get; set; }
    public string ItemCode { get; set; } = string.Empty;
    public string ItemName { get; set; } = string.Empty;
    public string UOM { get; set; } = string.Empty;
    public int WarehouseId { get; set; }
    public string WarehouseCode { get; set; } = string.Empty;
    public string WarehouseName { get; set; } = string.Empty;
    public DateTime FromDate { get; set; }
    public DateTime ToDate { get; set; }
    public decimal OpeningBalance { get; set; }
    public IReadOnlyList<StockLedgerRowResponse> Transactions { get; set; } = Array.Empty<StockLedgerRowResponse>();
    public decimal ClosingBalance { get; set; }
}
