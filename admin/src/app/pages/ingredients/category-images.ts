import { Component, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { MatSnackBar } from '@angular/material/snack-bar';

import { AdminApi } from '../../core/admin-api.service';
import { errorMessage } from '../../core/errors';
import { CATEGORY_LABEL, CategoryImage, IngredientCategory } from '../../core/models';
import { ImagePicker } from '../../shared/image-picker';

/**
 * "صور الأقسام": the picture on each ingredient group tile of the app's Home screen.
 * Saved as soon as a photo is uploaded or removed.
 */
@Component({
  selector: 'app-category-images',
  imports: [FormsModule, ImagePicker],
  template: `
    <section class="panel">
      <h2 class="panel-title">صور الأقسام</h2>
      <p class="muted small">
        الصورة اللي بتظهر على كل قسم في "أقسام المكونات" في الرئيسية. لو مفيش، التطبيق بيعرض صورته الجاهزة.
      </p>
      <div class="grid">
        @for (c of items(); track c.code) {
          <app-image-picker
            kind="category"
            [label]="label(c.code)"
            emptyText="صورة التطبيق"
            [ngModel]="c.image ?? ''"
            (ngModelChange)="save(c.code, $event)"
          />
        }
      </div>
    </section>
  `,
  styles: `
    .panel { margin-bottom: 18px; }
    .grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(300px, 1fr)); gap: 4px 20px; }
    .small { font-size: 13px; }
  `,
})
export class CategoryImages {
  private readonly api = inject(AdminApi);
  private readonly snack = inject(MatSnackBar);

  protected readonly items = signal<CategoryImage[]>([]);

  constructor() {
    this.api.categories().subscribe({
      next: (list) => this.items.set(list),
      error: (e: unknown) => this.snack.open(errorMessage(e), 'تمام', { duration: 5000 }),
    });
  }

  protected label(code: IngredientCategory): string {
    return CATEGORY_LABEL[code] ?? code;
  }

  protected save(code: IngredientCategory, image: string): void {
    this.api.setCategoryImage(code, image).subscribe({
      next: (saved) => {
        this.items.update((list) => list.map((c) => (c.code === code ? saved : c)));
        this.snack.open(image ? `اتحفظت صورة "${this.label(code)}"` : `اتشالت صورة "${this.label(code)}"`, undefined, {
          duration: 2500,
        });
      },
      error: (e: unknown) => this.snack.open(errorMessage(e), 'تمام', { duration: 5000 }),
    });
  }
}
