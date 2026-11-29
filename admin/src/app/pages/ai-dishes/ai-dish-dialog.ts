import { Component, inject } from '@angular/core';
import { MatButtonModule } from '@angular/material/button';
import { MAT_DIALOG_DATA, MatDialogModule } from '@angular/material/dialog';

import { AdminAiDish, AiDishStatus } from '../../core/models';

/** Full recipe of an AI dish, to review it before approving. Returns the chosen status. */
@Component({
  selector: 'app-ai-dish-dialog',
  imports: [MatDialogModule, MatButtonModule],
  template: `
    <h2 mat-dialog-title>{{ d.dish.name }}</h2>
    <mat-dialog-content>
      <p class="muted">
        {{ d.dish.subtitle }} · {{ d.dish.minutes }} دقيقة · {{ d.dish.level }} ·
        {{ d.dish.baseServings }} أفراد · من {{ d.provider }}
      </p>

      <h3>المكونات</h3>
      <ul>
        @for (i of d.dish.ingredients; track i.name) {
          <li>{{ i.name }} — {{ i.qty }} {{ i.unit }}</li>
        }
      </ul>

      <h3>الخطوات</h3>
      <ol>
        @for (s of d.dish.steps; track $index) {
          <li>
            {{ s.text }}
            @if (s.seconds > 0) {
              <span class="muted">({{ minutes(s.seconds) }} د)</span>
            }
          </li>
        }
      </ol>
    </mat-dialog-content>
    <mat-dialog-actions align="end">
      <button matButton mat-dialog-close>اقفل</button>
      @if (d.status !== 'REJECTED') {
        <button matButton [mat-dialog-close]="reject">ارفض</button>
      }
      @if (d.status !== 'TRUSTED') {
        <button matButton="filled" [mat-dialog-close]="trust">وافق واعرضها للكل</button>
      }
    </mat-dialog-actions>
  `,
  styles: `
    h3 { margin: 18px 0 6px; font-size: 16px; }
    li { margin-bottom: 4px; line-height: 1.6; }
  `,
})
export class AiDishDialog {
  protected readonly d = inject<AdminAiDish>(MAT_DIALOG_DATA);
  protected readonly trust: AiDishStatus = 'TRUSTED';
  protected readonly reject: AiDishStatus = 'REJECTED';

  protected minutes(seconds: number): number {
    return Math.round(seconds / 60);
  }
}
