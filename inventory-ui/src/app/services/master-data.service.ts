import { HttpClient, HttpParams } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable, forkJoin, map, of, switchMap } from 'rxjs';
import { environment } from '../../environments/environment';
import { Item, PagedResult, Warehouse } from '../models/api.models';

/** API max page size (the API clamps pageSize to 100). */
const PAGE_SIZE = 100;

@Injectable({ providedIn: 'root' })
export class MasterDataService {
  private readonly http = inject(HttpClient);
  private readonly base = environment.apiBaseUrl;

  /** All ACTIVE items, for dropdowns. */
  getActiveItems(): Observable<Item[]> {
    return this.fetchAllPages<Item>(`${this.base}/items`);
  }

  /** All ACTIVE warehouses, for dropdowns. */
  getActiveWarehouses(): Observable<Warehouse[]> {
    return this.fetchAllPages<Warehouse>(`${this.base}/warehouses`);
  }

  /**
   * The list endpoints are paged (max 100/page). Fetch page 1, then any remaining pages
   * in parallel, so dropdowns are complete even with more than 100 records.
   */
  private fetchAllPages<T>(url: string): Observable<T[]> {
    const page = (n: number) =>
      this.http.get<PagedResult<T>>(url, {
        params: new HttpParams()
          .set('isActive', true)
          .set('page', n)
          .set('pageSize', PAGE_SIZE)
      });

    return page(1).pipe(
      switchMap((first) => {
        if (first.totalPages <= 1) {
          return of(first.items);
        }
        const rest = Array.from({ length: first.totalPages - 1 }, (_, i) => page(i + 2));
        return forkJoin(rest).pipe(map((pages) => [first, ...pages].flatMap((p) => p.items)));
      })
    );
  }
}
