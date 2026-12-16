import { DatePipe } from '@angular/common';
import { Component, computed, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { MatButtonModule } from '@angular/material/button';
import { MatButtonToggleModule } from '@angular/material/button-toggle';
import { MatDialog } from '@angular/material/dialog';
import { MatFormFieldModule } from '@angular/material/form-field';
import { MatIconModule } from '@angular/material/icon';
import { MatInputModule } from '@angular/material/input';
import { MatProgressBarModule } from '@angular/material/progress-bar';
import { MatSnackBar } from '@angular/material/snack-bar';
import { MatTableModule } from '@angular/material/table';
import { MatTooltipModule } from '@angular/material/tooltip';

import { AdminApi } from '../../core/admin-api.service';
import { errorMessage } from '../../core/errors';
import { AdminRating } from '../../core/models';
import { ConfirmData, ConfirmDialog } from '../../shared/confirm-dialog';
import { matchesQuery } from '../../shared/search';
import { RatingViewDialog } from './rating-view-dialog';

/**
 * Stars and comments people left after cooking (the newest 300).
 * Comments show on the recipe page in the app right away; remove anything rude here.
 */
@Component({
  selector: 'app-rating-list',
  imports: [
    DatePipe,
    FormsModule,
    MatFormFieldModule,
    MatInputModule,
    MatTableModule,
    MatButtonModule,
    MatButtonToggleModule,
    MatIconModule,
    MatTooltipModule,
    MatProgressBarModule,
  ],
  template: `
    <div class="page-header">
      <div>
        <h1>التقييمات</h1>
        <div class="sub">النجوم والتعليقات بعد الطبخ · التعليقات بتظهر في صفحة الوصفة على طول، امسح أي حاجة مش لايقة</div>
      </div>
      <span class="grow"></span>
      <mat-form-field appearance="outline" subscriptSizing="dynamic" class="search">
        <mat-icon matPrefix>search</mat-icon>
        <input
          matInput
          placeholder="دوّر بالأكلة أو التعليق"
          [ngModel]="query()"
          (ngModelChange)="query.set($event)"
          aria-label="دوّر في التقييمات"
        />
      </mat-form-field>
      <mat-button-toggle-group
        [value]="commentsOnly()"
        (change)="setCommentsOnly($event.value)"
        aria-label="فلتر"
        hideSingleSelectionIndicator
      >
        <mat-button-toggle [value]="true">بتعليق</mat-button-toggle>
        <mat-button-toggle [value]="false">الكل</mat-button-toggle>
      </mat-button-toggle-group>
    </div>

    @if (loading()) {
      <mat-progress-bar mode="indeterminate" />
    } @else if (filtered().length === 0) {
      <p class="empty">مفيش تقييمات لسه</p>
    } @else {
      <table mat-table [dataSource]="filtered()" class="card-table">
        <ng-container matColumnDef="dish">
          <th mat-header-cell *matHeaderCellDef>الأكلة</th>
          <td mat-cell *matCellDef="let r">
            <strong>{{ r.dishName }}</strong>
            <div class="muted">{{ r.name ?? 'من غير تسجيل' }} · {{ r.createdAt | date: 'd/M/yyyy h:mm a' }}</div>
          </td>
        </ng-container>
        <ng-container matColumnDef="stars">
          <th mat-header-cell *matHeaderCellDef>النجوم</th>
          <td mat-cell *matCellDef="let r" class="stars" [attr.aria-label]="r.stars + ' من 5'">
            {{ '★'.repeat(r.stars) }}<span class="off">{{ '★'.repeat(5 - r.stars) }}</span>
          </td>
        </ng-container>
        <ng-container matColumnDef="comment">
          <th mat-header-cell *matHeaderCellDef>التعليق</th>
          <td mat-cell *matCellDef="let r" class="comment">{{ r.comment ?? '—' }}</td>
        </ng-container>
        <ng-container matColumnDef="actions">
          <th mat-header-cell *matHeaderCellDef></th>
          <td mat-cell *matCellDef="let r" class="actions">
            <button matIconButton (click)="view(r)" matTooltip="عرض" [attr.aria-label]="'عرض ' + 'تقييم ' + r.dishName">
              <mat-icon>visibility</mat-icon>
            </button>
            <button matIconButton matTooltip="امسح التقييم" aria-label="امسح التقييم" (click)="remove(r)">
              <mat-icon>delete_outline</mat-icon>
            </button>
          </td>
        </ng-container>
        <tr mat-header-row *matHeaderRowDef="columns"></tr>
        <tr mat-row *matRowDef="let row; columns: columns"></tr>
      </table>
    }
  `,
  styles: `
    .stars { color: #f3b23f; white-space: nowrap; letter-spacing: 1px; }
    .stars .off { opacity: 0.25; }
    .comment { white-space: pre-line; max-width: 480px; }
    .muted { opacity: 0.7; font-size: 13px; }
    .actions { white-space: nowrap; text-align: end; }
    .empty { opacity: 0.7; padding: 24px 0; }
  `,
})
export class RatingListPage {
  private readonly api = inject(AdminApi);
  private readonly dialog = inject(MatDialog);
  private readonly snack = inject(MatSnackBar);

  protected readonly columns = ['dish', 'stars', 'comment', 'actions'];
  protected readonly rows = signal<AdminRating[]>([]);
  protected readonly loading = signal(true);
  protected readonly commentsOnly = signal(true);
  protected readonly query = signal('');
  protected readonly filtered = computed(() => {
    const q = this.query();
    return this.rows().filter((r) => matchesQuery(q, r.dishName, r.comment ?? '', r.name ?? ''));
  });

  constructor() {
    this.load();
  }

  protected setCommentsOnly(value: boolean): void {
    this.commentsOnly.set(value);
    this.load();
  }

  private load(): void {
    this.loading.set(true);
    this.api.ratings(this.commentsOnly()).subscribe({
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

  protected view(row: AdminRating): void {
    this.dialog.open(RatingViewDialog, { data: row, width: '520px' });
  }

  protected remove(row: AdminRating): void {
    const data: ConfirmData = {
      title: `مسح تقييم "${row.dishName}"؟`,
      message: 'النجوم والتعليق هيتمسحوا ومش هيظهروا في التطبيق.',
      confirm: 'مسح',
      danger: true,
    };
    this.dialog
      .open(ConfirmDialog, { data })
      .afterClosed()
      .subscribe((ok) => {
        if (!ok) return;
        this.api.deleteRating(row.id).subscribe({
          next: () => {
            this.rows.update((list) => list.filter((r) => r.id !== row.id));
            this.snack.open('اتمسح', undefined, { duration: 2500 });
          },
          error: (e: unknown) => this.snack.open(errorMessage(e), 'تمام', { duration: 5000 }),
        });
      });
  }
}
