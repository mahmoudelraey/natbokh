import { Injectable } from '@angular/core';
import { MatPaginatorIntl } from '@angular/material/paginator';

/** Arabic texts for the table paginator. */
@Injectable()
export class ArabicPaginatorIntl extends MatPaginatorIntl {
  override itemsPerPageLabel = 'في الصفحة:';
  override nextPageLabel = 'الصفحة اللي بعدها';
  override previousPageLabel = 'الصفحة اللي قبلها';
  override firstPageLabel = 'أول صفحة';
  override lastPageLabel = 'آخر صفحة';

  override getRangeLabel = (page: number, pageSize: number, length: number): string => {
    if (length === 0) return 'مفيش نتايج';
    const start = page * pageSize + 1;
    const end = Math.min(start + pageSize - 1, length);
    return `من ${start} إلى ${end} · الإجمالي ${length}`;
  };
}
