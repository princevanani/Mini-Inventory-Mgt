namespace InventoryApi.Models.Entities;

public class WarehouseStock
{
    public int Id { get; set; }
    public int ItemId { get; set; }
    public int WarehouseId { get; set; }
    public decimal Quantity { get; set; }
    public decimal WeightedAvgRate { get; set; }
    public decimal TotalValue { get; set; }
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;

    public Item Item { get; set; } = null!;
    public Warehouse Warehouse { get; set; } = null!;
}
