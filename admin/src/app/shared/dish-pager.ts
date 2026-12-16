import { Component, ElementRef, inject, input } from '@angular/core';
import { MatPaginatorIntl, MatPaginatorModule, PageEvent } from '@angular/material/paginator';

import { ArabicPaginatorIntl } from './arabic-paginator';
import { DishFilterState } from './dish-list-state';

/** Page buttons under a dishes table. */
@Component({
  selector: 'app-dish-pager',
  imports: [MatPaginatorModule],
  providers: [{ provide: MatPaginatorIntl, useClass: ArabicPaginatorIntl }],
  template: `
    <mat-paginator
      [length]="total()"
      [pageIndex]="state().page(total())"
      [pageSize]="state().pageSize()"
      [pageSizeOptions]="[10, 20, 50, 100]"
      (page)="change($event)"
      showFirstLastButtons
      aria-label="صفحات الأكلات"
    />
  `,
  styles: `mat-paginator { background: transparent; }`,
})
export class DishPager {
  readonly state = input.required<DishFilterState>();
  /** Dishes in all pages, after the filters. */
  readonly total = input.required<number>();

  private readonly host = inject<ElementRef<HTMLElement>>(ElementRef);

  protected change(e: PageEvent): void {
    this.state().setPage(e);
    // The pager is under the table: show the new page from its first row.
    const top = this.host.nativeElement.parentElement?.querySelector<HTMLElement>('app-dish-filters');
    if (top) {
      top.style.scrollMarginTop = '80px'; // below the top bar
      top.scrollIntoView({ block: 'start' });
    }
  }
}
