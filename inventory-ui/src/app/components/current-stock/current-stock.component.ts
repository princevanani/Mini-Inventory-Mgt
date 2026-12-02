import { DecimalPipe } from '@angular/common';
import { Component, OnDestroy, OnInit, computed, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Subscription, forkJoin } from 'rxjs';
import { CurrentStockReport, CurrentStockRow, Item, Warehouse } from '../../models/api.models';
import { MasterDataService } from '../../services/master-data.service';
import { ReportService } from '../../services/report.service';
import { toErrorMessage } from '../../services/error-message';

type SortKey = 'itemCode' | 'itemName' | 'warehouseCode' | 'quantity' | 'averageRate' | 'value';
type SortDir = 'asc' | 'desc';

interface Column {
  key: SortKey;
  label: string;
  numeric: boolean;
}

@Component({
  selector: 'app-current-stock',
  standalone: true,
  imports: [FormsModule, DecimalPipe],
  templateUrl: './current-stock.component.html',
  styleUrl: './current-stock.component.css'
})
export class CurrentStockComponent implements OnInit, OnDestroy {
  private readonly masterData = inject(MasterDataService);
  private readonly reportService = inject(ReportService);

  /** Consistent number formats used across the grid. */
  readonly qtyFormat = '1.0-4';
  readonly rateFormat = '1.2-4';
  readonly valueFormat = '1.2-2';

  readonly columns: Column[] = [
    { key: 'itemCode', label: 'Item Code', numeric: false },
    { key: 'itemName', label: 'Item Name', numeric: false },
    { key: 'warehouseCode', label: 'Warehouse', numeric: false },
    { key: 'quantity', label: 'Quantity', numeric: true },
    { key: 'averageRate', label: 'Average Rate', numeric: true },
    { key: 'value', label: 'Value', numeric: true }
  ];

  // Dropdown data
  readonly items = signal<Item[]>([]);
  readonly warehouses = signal<Warehouse[]>([]);
  readonly loadingMasters = signal(true);
  readonly mastersError = signal<string | null>(null);

  // Filters (bound to the form controls)
  selectedWarehouseId: number | null = null;
  selectedItemId: number | null = null;
  includeZeroStock = false;

  // Report state
  readonly report = signal<CurrentStockReport | null>(null);
  readonly loadingReport = signal(false);
  readonly reportError = signal<string | null>(null);

  // Sorting
  readonly sortKey = signal<SortKey | null>(null);
  readonly sortDir = signal<SortDir>('asc');

  readonly sortedRows = computed<CurrentStockRow[]>(() => {
    const rows = this.report()?.items ?? [];
    const key = this.sortKey();
    if (!key) {
      return rows;
    }
    const factor = this.sortDir() === 'asc' ? 1 : -1;
    return [...rows].sort((a, b) => {
      const av = a[key];
      const bv = b[key];
      const cmp =
        typeof av === 'number' && typeof bv === 'number'
          ? av - bv
          : String(av).localeCompare(String(bv), undefined, { numeric: true, sensitivity: 'base' });
      return cmp * factor;
    });
  });

  readonly hasRows = computed(() => (this.report()?.items.length ?? 0) > 0);
  readonly totalValue = computed(() => this.report()?.totalValue ?? 0);

  private reportSub?: Subscription;

  ngOnInit(): void {
    this.loadMasters();
    this.search();
  }

  ngOnDestroy(): void {
    this.reportSub?.unsubscribe();
  }

  loadMasters(): void {
    this.loadingMasters.set(true);
    this.mastersError.set(null);

    forkJoin({
      items: this.masterData.getActiveItems(),
      warehouses: this.masterData.getActiveWarehouses()
    }).subscribe({
      next: ({ items, warehouses }) => {
        this.items.set(items);
        this.warehouses.set(warehouses);
        this.loadingMasters.set(false);
      },
      error: (err) => {
        this.mastersError.set(toErrorMessage(err, 'Could not load the item and warehouse lists.'));
        this.loadingMasters.set(false);
      }
    });
  }

  search(): void {
    // Cancel any in-flight request so a slow older response can't overwrite a newer one.
    this.reportSub?.unsubscribe();
    this.loadingReport.set(true);
    this.reportError.set(null);

    this.reportSub = this.reportService
      .getCurrentStock({
        warehouseId: this.selectedWarehouseId,
        itemId: this.selectedItemId,
        includeZeroStock: this.includeZeroStock
      })
      .subscribe({
        next: (report) => {
          this.report.set(report);
          this.loadingReport.set(false);
        },
        error: (err) => {
          this.report.set(null);
          this.reportError.set(toErrorMessage(err, 'Could not load the stock report.'));
          this.loadingReport.set(false);
        }
      });
  }

  clear(): void {
    this.selectedWarehouseId = null;
    this.selectedItemId = null;
    this.includeZeroStock = false;
    this.search();
  }

  sortBy(key: SortKey): void {
    if (this.sortKey() === key) {
      this.sortDir.set(this.sortDir() === 'asc' ? 'desc' : 'asc');
    } else {
      this.sortKey.set(key);
      this.sortDir.set('asc');
    }
  }

  sortIndicator(key: SortKey): string {
    if (this.sortKey() !== key) {
      return '';
    }
    return this.sortDir() === 'asc' ? '▲' : '▼';
  }

  ariaSort(key: SortKey): 'ascending' | 'descending' | 'none' {
    if (this.sortKey() !== key) {
      return 'none';
    }
    return this.sortDir() === 'asc' ? 'ascending' : 'descending';
  }
}
