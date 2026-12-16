import { Component, inject, signal } from '@angular/core';
import { MatButtonModule } from '@angular/material/button';
import { MAT_DIALOG_DATA, MatDialogModule } from '@angular/material/dialog';
import { MatIconModule } from '@angular/material/icon';

import { AdminApi } from '../../core/admin-api.service';
import { AdminIngredient, CATEGORY_LABEL } from '../../core/models';

/** An ingredient, read only, with the dishes that use it. Returns 'edit' to open the editor. */
@Component({
  selector: 'app-ingredient-view-dialog',
  imports: [MatDialogModule, MatButtonModule, MatIconModule],
  template: `
    <h2 mat-dialog-title>{{ i.name }}</h2>
    <mat-dialog-content>
      @if (i.image) {
        <img class="photo" [src]="i.image" [alt]="i.name" />
      } @else if (i.emoji) {
        <div class="emoji">{{ i.emoji }}</div>
      }
      <dl>
        <dt>القسم</dt>
        <dd>{{ i.category ? categoryLabel[i.category] : '—' }}</dd>
        <dt>النوع</dt>
        <dd>
          @if (i.selectable) {
            <span class="tag lime">اختيار</span>
          }
          @if (i.staple) {
            <span class="tag">أساسي</span>
          }
          @if (!i.selectable && !i.staple) {
            <span class="tag coral">في الوصفات بس</span>
          }
        </dd>
        <dt>أسماء تانية</dt>
        <dd>{{ i.aliases.join('، ') || '—' }}</dd>
        <dt>الترتيب</dt>
        <dd>{{ i.sortOrder }}</dd>
        <dt>مستخدم في</dt>
        <dd>
          {{ i.usedInDishes }} أكلة
          @if (dishes().length) {
            <div class="muted">{{ dishes().join('، ') }}</div>
          }
        </dd>
      </dl>
    </mat-dialog-content>
    <mat-dialog-actions align="end">
      <button matButton mat-dialog-close>اقفل</button>
      <button matButton="filled" mat-dialog-close="edit"><mat-icon>edit</mat-icon> تعديل</button>
    </mat-dialog-actions>
  `,
  styles: `
    .photo { width: 120px; height: 120px; border-radius: 16px; object-fit: cover; }
    .emoji { font-size: 56px; line-height: 1.3; }
    dl { display: grid; grid-template-columns: auto 1fr; gap: 10px 20px; margin: 12px 0 0; line-height: 1.6; }
    dt { color: var(--mat-sys-on-surface-variant); white-space: nowrap; }
    dd { margin: 0; }
  `,
})
export class IngredientViewDialog {
  protected readonly i = inject<AdminIngredient>(MAT_DIALOG_DATA);
  protected readonly categoryLabel = CATEGORY_LABEL;
  protected readonly dishes = signal<string[]>([]);

  constructor() {
    if (this.i.usedInDishes) {
      inject(AdminApi)
        .dishes()
        .subscribe({
          next: (list) =>
            this.dishes.set(
              list.filter((d) => d.ingredients.some((l) => l.name === this.i.name)).map((d) => d.name),
            ),
          error: () => {}, // the count is still shown
        });
    }
  }
}
