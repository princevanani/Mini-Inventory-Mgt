import { Component } from '@angular/core';
import { CurrentStockComponent } from './components/current-stock/current-stock.component';

@Component({
  selector: 'app-root',
  standalone: true,
  imports: [CurrentStockComponent],
  template: `
    <header class="app-header">
      <h1>Mini Inventory</h1>
    </header>
    <main class="app-main">
      <app-current-stock />
    </main>
  `
})
export class AppComponent {}
