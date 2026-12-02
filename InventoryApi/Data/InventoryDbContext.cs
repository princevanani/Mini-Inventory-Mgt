using InventoryApi.Models.Entities;
using Microsoft.EntityFrameworkCore;

namespace InventoryApi.Data;

public class InventoryDbContext : DbContext
{
    public InventoryDbContext(DbContextOptions<InventoryDbContext> options) : base(options)
    {
    }

    public DbSet<Item> Items => Set<Item>();
    public DbSet<Warehouse> Warehouses => Set<Warehouse>();
    public DbSet<DocumentSequence> DocumentSequences => Set<DocumentSequence>();
    public DbSet<StockTransaction> StockTransactions => Set<StockTransaction>();
    public DbSet<StockTransactionLine> StockTransactionLines => Set<StockTransactionLine>();
    public DbSet<WarehouseStock> WarehouseStocks => Set<WarehouseStock>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);

        modelBuilder.Entity<Item>(entity =>
        {
            entity.ToTable("Items");
            entity.HasKey(e => e.Id);
            entity.Property(e => e.Code).HasMaxLength(50).IsRequired();
            entity.Property(e => e.Name).HasMaxLength(200).IsRequired();
            entity.Property(e => e.UOM).HasMaxLength(20).IsRequired();
            entity.Property(e => e.IsActive).HasDefaultValue(true);
            entity.HasIndex(e => e.Code).IsUnique().HasDatabaseName("UX_Items_Code");
            entity.HasIndex(e => e.Name).HasDatabaseName("IX_Items_Name");
        });

        modelBuilder.Entity<Warehouse>(entity =>
        {
            entity.ToTable("Warehouses");
            entity.HasKey(e => e.Id);
            entity.Property(e => e.Code).HasMaxLength(50).IsRequired();
            entity.Property(e => e.Name).HasMaxLength(200).IsRequired();
            entity.Property(e => e.IsActive).HasDefaultValue(true);
            entity.HasIndex(e => e.Code).IsUnique().HasDatabaseName("UX_Warehouses_Code");
            entity.HasIndex(e => e.Name).HasDatabaseName("IX_Warehouses_Name");
        });

        modelBuilder.Entity<DocumentSequence>(entity =>
        {
            entity.ToTable("DocumentSequences");
            entity.HasKey(e => e.DocumentType);
            entity.Property(e => e.DocumentType).HasMaxLength(10).IsRequired();
            entity.Property(e => e.LastNumber).IsRequired();

            entity.HasData(
                new DocumentSequence { DocumentType = DocumentTypes.Receipt, LastNumber = 0 },
                new DocumentSequence { DocumentType = DocumentTypes.Issue, LastNumber = 0 }
            );
        });

        modelBuilder.Entity<StockTransaction>(entity =>
        {
            entity.ToTable("StockTransactions", t =>
            {
                t.HasCheckConstraint("CK_StockTransactions_DocumentType", "DocumentType IN ('GRN', 'ISS')");
            });
            entity.HasKey(e => e.Id);
            entity.Property(e => e.DocumentNo).HasMaxLength(30).IsRequired();
            entity.Property(e => e.DocumentType).HasMaxLength(10).IsRequired();
            entity.Property(e => e.Remarks).HasMaxLength(500);
            entity.Property(e => e.IsCancelled).HasDefaultValue(false);

            entity.HasIndex(e => e.DocumentNo).IsUnique().HasDatabaseName("UX_StockTransactions_DocumentNo");
            entity.HasIndex(e => new { e.WarehouseId, e.TransactionDate, e.IsCancelled })
                .HasDatabaseName("IX_StockTransactions_Warehouse_Date_Cancelled");
            entity.HasIndex(e => new { e.DocumentType, e.TransactionDate, e.IsCancelled })
                .HasDatabaseName("IX_StockTransactions_Type_Date_Cancelled");

            entity.HasOne(e => e.Warehouse)
                .WithMany(w => w.Transactions)
                .HasForeignKey(e => e.WarehouseId)
                .OnDelete(DeleteBehavior.Restrict);
        });

        modelBuilder.Entity<StockTransactionLine>(entity =>
        {
            entity.ToTable("StockTransactionLines", t =>
            {
                t.HasCheckConstraint("CK_StockTransactionLines_Quantity", "Quantity > 0");
                t.HasCheckConstraint("CK_StockTransactionLines_Rate", "Rate >= 0");
            });
            entity.HasKey(e => e.Id);
            entity.Property(e => e.Quantity).HasPrecision(18, 4);
            entity.Property(e => e.Rate).HasPrecision(18, 4);
            entity.Property(e => e.LineValue).HasPrecision(18, 4);

            entity.HasIndex(e => new { e.ItemId, e.StockTransactionId })
                .HasDatabaseName("IX_StockTransactionLines_Item_Transaction");

            entity.HasOne(e => e.StockTransaction)
                .WithMany(t => t.Lines)
                .HasForeignKey(e => e.StockTransactionId)
                .OnDelete(DeleteBehavior.Cascade);

            entity.HasOne(e => e.Item)
                .WithMany(i => i.TransactionLines)
                .HasForeignKey(e => e.ItemId)
                .OnDelete(DeleteBehavior.Restrict);
        });

        modelBuilder.Entity<WarehouseStock>(entity =>
        {
            entity.ToTable("WarehouseStocks", t =>
            {
                t.HasCheckConstraint("CK_WarehouseStocks_Quantity_NonNegative", "Quantity >= 0");
                t.HasCheckConstraint("CK_WarehouseStocks_TotalValue_NonNegative", "TotalValue >= 0");
            });
            entity.HasKey(e => e.Id);
            entity.Property(e => e.Quantity).HasPrecision(18, 4);
            entity.Property(e => e.WeightedAvgRate).HasPrecision(18, 4);
            entity.Property(e => e.TotalValue).HasPrecision(18, 4);

            entity.HasIndex(e => new { e.ItemId, e.WarehouseId })
                .IsUnique()
                .HasDatabaseName("UX_WarehouseStocks_Item_Warehouse");

            entity.HasOne(e => e.Item)
                .WithMany(i => i.WarehouseStocks)
                .HasForeignKey(e => e.ItemId)
                .OnDelete(DeleteBehavior.Restrict);

            entity.HasOne(e => e.Warehouse)
                .WithMany(w => w.WarehouseStocks)
                .HasForeignKey(e => e.WarehouseId)
                .OnDelete(DeleteBehavior.Restrict);
        });
    }
}
