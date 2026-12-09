import { Component, inject } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { MatButtonModule } from '@angular/material/button';
import { MAT_DIALOG_DATA, MatDialogModule } from '@angular/material/dialog';
import { MatSnackBar } from '@angular/material/snack-bar';

import { AdminApi } from '../../core/admin-api.service';
import { errorMessage } from '../../core/errors';
import { AdminAiDish, AiDishStatus } from '../../core/models';
import { ImagePicker } from '../../shared/image-picker';

/** Full recipe of an AI dish, to review it before approving. Returns the chosen status. */
@Component({
  selector: 'app-ai-dish-dialog',
  imports: [MatDialogModule, MatButtonModule, FormsModule, ImagePicker],
  template: `
    <h2 mat-dialog-title>{{ d.dish.name }}</h2>
    <mat-dialog-content>
      <p class="muted">
        {{ d.dish.subtitle }} · {{ d.dish.minutes }} دقيقة · {{ d.dish.level }} ·
        {{ d.dish.baseServings }} أفراد · من {{ d.provider }}
      </p>

      <h3>الصور</h3>
      <app-image-picker
        kind="dish"
        label="صورة الكارت"
        hint="الطبق من فوق. بتتحفظ على طول."
        [ngModel]="d.dish.cardImage ?? ''"
        (ngModelChange)="saveImages($event, d.dish.heroImage ?? '')"
      />
      <app-image-picker
        kind="dish"
        label="صورة الوصفة"
        hint="صورة عريضة لأعلى صفحة الوصفة."
        [wide]="true"
        [ngModel]="d.dish.heroImage ?? ''"
        (ngModelChange)="saveImages(d.dish.cardImage ?? '', $event)"
      />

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

  private readonly api = inject(AdminApi);
  private readonly snack = inject(MatSnackBar);

  /** Photos are saved at once (the list shows the new ones after the dialog closes). */
  protected saveImages(cardImage: string, heroImage: string): void {
    this.api.setAiDishImages(this.d.dish.id, cardImage, heroImage).subscribe({
      next: () => {
        this.d.dish.cardImage = cardImage || null;
        this.d.dish.heroImage = heroImage || null;
        this.snack.open('اتحفظت الصور', undefined, { duration: 2000 });
      },
      error: (e: unknown) => this.snack.open(errorMessage(e), 'تمام', { duration: 5000 }),
    });
  }

  protected minutes(seconds: number): number {
    return Math.round(seconds / 60);
  }
}
