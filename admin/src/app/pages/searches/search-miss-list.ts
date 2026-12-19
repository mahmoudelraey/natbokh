import { DatePipe } from '@angular/common';
import { Component, inject, signal } from '@angular/core';
import { MatButtonModule } from '@angular/material/button';
import { MatIconModule } from '@angular/material/icon';
import { MatProgressBarModule } from '@angular/material/progress-bar';
import { MatSnackBar } from '@angular/material/snack-bar';
import { MatTableModule } from '@angular/material/table';
import { MatTooltipModule } from '@angular/material/tooltip';
import { RouterLink } from '@angular/router';

import { AdminApi } from '../../core/admin-api.service';
import { errorMessage } from '../../core/errors';
import { SearchMiss } from '../../core/models';

/**
 * Searches in the app that found no dish, most searched first: which recipes to add next.
 * Only the words are kept (no phone, no user). A search that now finds one of our dishes
 * disappears from here by itself.
 */
@Component({
  selector: 'app-search-miss-list',
  imports: [DatePipe, RouterLink, MatTableModule, MatButtonModule, MatIconModule, MatTooltipModule, MatProgressBarModule],
  template: `
    <div class="page-header">
      <div>
        <h1>اللي الناس دوّرت عليه</h1>
        <div class="sub">
          أكلات الناس دوّرت عليها في التطبيق وملقتهاش · الأكتر تدوير الأول · ضيف الوصفة أو امسحها لو مش أكلة
        </div>
      </div>
    </div>

    @if (loading()) {
      <mat-progress-bar mode="indeterminate" />
    }

    @if (!loading() && rows().length === 0) {
      <p class="empty">مفيش لسه: كل اللي الناس دوّرت عليه لقوه</p>
    } @else {
      <div class="table-wrap">
        <table mat-table [dataSource]="rows()">
          <ng-container matColumnDef="query">
            <th mat-header-cell *matHeaderCellDef>اللي اتكتب</th>
            <td mat-cell *matCellDef="let r"><strong>{{ r.query }}</strong></td>
          </ng-container>

          <ng-container matColumnDef="times">
            <th mat-header-cell *matHeaderCellDef>كام مرة</th>
            <td mat-cell *matCellDef="let r">{{ r.times }}</td>
          </ng-container>

          <ng-container matColumnDef="when">
            <th mat-header-cell *matHeaderCellDef>آخر مرة</th>
            <td mat-cell *matCellDef="let r" class="muted">
              {{ r.lastAt | date: 'd/M/yyyy' }}
              <span class="small">· أول مرة {{ r.firstAt | date: 'd/M' }}</span>
            </td>
          </ng-container>

          <ng-container matColumnDef="actions">
            <th mat-header-cell *matHeaderCellDef></th>
            <td mat-cell *matCellDef="let r" class="actions">
              <a mat-stroked-button routerLink="/dishes/new">
                <mat-icon>add</mat-icon> ضيف الوصفة
              </a>
              <button mat-icon-button matTooltip="امسحها من هنا" (click)="dismiss(r)" [attr.aria-label]="'امسح ' + r.query">
                <mat-icon>delete_outline</mat-icon>
              </button>
            </td>
          </ng-container>

          <tr mat-header-row *matHeaderRowDef="columns"></tr>
          <tr mat-row *matRowDef="let row; columns: columns"></tr>
        </table>
      </div>
    }
  `,
  styles: `
    .empty { opacity: 0.7; padding: 24px 0; }
    .muted { color: var(--mat-sys-on-surface-variant); }
    .small { font-size: 12px; }
    .actions { white-space: nowrap; text-align: end; }
    .actions a { margin-inline-end: 4px; }
  `,
})
export class SearchMissListPage {
  private readonly api = inject(AdminApi);
  private readonly snack = inject(MatSnackBar);

  protected readonly columns = ['query', 'times', 'when', 'actions'];
  protected readonly rows = signal<SearchMiss[]>([]);
  protected readonly loading = signal(true);

  constructor() {
    this.api.searchMisses().subscribe({
      next: (rows) => {
        this.rows.set(rows);
        this.loading.set(false);
      },
      error: (e: unknown) => {
        this.loading.set(false);
        this.snack.open(errorMessage(e), 'تمام', { duration: 5000 });
      },
    });
  }

  protected dismiss(row: SearchMiss): void {
    this.api.dismissSearchMiss(row.key).subscribe({
      next: () => {
        this.rows.update((list) => list.filter((r) => r.key !== row.key));
        this.snack.open('اتمسحت', undefined, { duration: 2500 });
      },
      error: (e: unknown) => this.snack.open(errorMessage(e), 'تمام', { duration: 5000 }),
    });
  }
}
