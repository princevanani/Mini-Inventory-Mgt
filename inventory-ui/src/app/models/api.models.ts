export interface PagedResult<T> {
  items: T[];
  totalCount: number;
  page: number;
  pageSize: number;
  totalPages: number;
}

export interface ApiErrorResponse {
  message: string;
  errors?: string[] | null;
}

export interface Item {
  id: number;
  code: string;
  name: string;
  uom: string;
  isActive: boolean;
  createdAt: string;
  updatedAt: string | null;
}

export interface Warehouse {
  id: number;
  code: string;
  name: string;
  isActive: boolean;
  createdAt: string;
  updatedAt: string | null;
}

export interface CurrentStockRow {
  itemId: number;
  itemCode: string;
  itemName: string;
  uom: string;
  warehouseId: number;
  warehouseCode: string;
  warehouseName: string;
  quantity: number;
  averageRate: number;
  value: number;
}

export interface CurrentStockReport {
  items: CurrentStockRow[];
  totalValue: number;
}

export interface CurrentStockFilter {
  warehouseId: number | null;
  itemId: number | null;
  includeZeroStock: boolean;
}
