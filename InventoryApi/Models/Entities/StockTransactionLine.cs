namespace InventoryApi.Models.Entities;

public class StockTransactionLine
{
    public int Id { get; set; }
    public int StockTransactionId { get; set; }
    public int LineNumber { get; set; }
    public int ItemId { get; set; }
    public decimal Quantity { get; set; }
    public decimal Rate { get; set; }
    public decimal LineValue { get; set; }

    public StockTransaction StockTransaction { get; set; } = null!;
    public Item Item { get; set; } = null!;
}
