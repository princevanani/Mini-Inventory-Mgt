namespace InventoryApi.Models.Entities;

public class DocumentSequence
{
    public string DocumentType { get; set; } = string.Empty; // "GRN" or "ISS"
    public int LastNumber { get; set; }
}
