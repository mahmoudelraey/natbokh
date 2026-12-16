import { DatePipe } from '@angular/common';
import { Component, inject } from '@angular/core';
import { MatButtonModule } from '@angular/material/button';
import { MAT_DIALOG_DATA, MatDialogModule } from '@angular/material/dialog';

import { AdminRating } from '../../core/models';

/** A rating with its whole comment, read only. */
@Component({
  selector: 'app-rating-view-dialog',
  imports: [DatePipe, MatDialogModule, MatButtonModule],
  template: `
    <h2 mat-dialog-title>{{ r.dishName }}</h2>
    <mat-dialog-content>
      <div class="stars" role="img" [attr.aria-label]="r.stars + ' من 5'">
        {{ '★'.repeat(r.stars) }}<span class="off">{{ '★'.repeat(5 - r.stars) }}</span>
      </div>
      <p class="comment">{{ r.comment ?? 'من غير تعليق' }}</p>
      <p class="muted">{{ r.name ?? 'من غير تسجيل' }} · {{ r.createdAt | date: 'd/M/yyyy h:mm a' }}</p>
    </mat-dialog-content>
    <mat-dialog-actions align="end">
      <button matButton mat-dialog-close>اقفل</button>
    </mat-dialog-actions>
  `,
  styles: `
    .stars { color: #f3b23f; font-size: 24px; letter-spacing: 2px; }
    .stars .off { opacity: 0.25; }
    .comment { white-space: pre-line; overflow-wrap: anywhere; line-height: 1.7; }
  `,
})
export class RatingViewDialog {
  protected readonly r = inject<AdminRating>(MAT_DIALOG_DATA);
}
