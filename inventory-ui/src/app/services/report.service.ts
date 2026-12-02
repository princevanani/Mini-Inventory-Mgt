import { HttpClient, HttpParams } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';
import { environment } from '../../environments/environment';
import { CurrentStockFilter, CurrentStockReport } from '../models/api.models';

@Injectable({ providedIn: 'root' })
export class ReportService {
  private readonly http = inject(HttpClient);
  private readonly base = environment.apiBaseUrl;

  getCurrentStock(filter: CurrentStockFilter): Observable<CurrentStockReport> {
    let params = new HttpParams().set('includeZeroStock', filter.includeZeroStock);
    if (filter.warehouseId !== null) {
      params = params.set('warehouseId', filter.warehouseId);
    }
    if (filter.itemId !== null) {
      params = params.set('itemId', filter.itemId);
    }
    return this.http.get<CurrentStockReport>(`${this.base}/reports/current-stock`, { params });
  }
}
