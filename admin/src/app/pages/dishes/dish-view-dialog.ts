import { Component, inject, signal } from '@angular/core';
import { MatButtonModule } from '@angular/material/button';
import { MAT_DIALOG_DATA, MatDialogModule } from '@angular/material/dialog';
import { MatIconModule } from '@angular/material/icon';
import { RouterLink } from '@angular/router';

import { AdminApi } from '../../core/admin-api.service';
import { Dish } from '../../core/models';
import { DishRecipe } from '../../shared/dish-recipe';

/** One of our own dishes, read only, with a button to edit it. */
@Component({
  selector: 'app-dish-view-dialog',
  imports: [MatDialogModule, MatButtonModule, MatIconModule, RouterLink, DishRecipe],
  template: `
    <h2 mat-dialog-title>{{ dish.name }}</h2>
    <mat-dialog-content>
      @if (photo(); as src) {
        <img class="photo" [src]="src" [alt]="dish.name" />
      }
      <p class="muted">
        @if (dish.subtitle) {
          {{ dish.subtitle }} ·
        }
        {{ dish.minutes }} دقيقة · {{ dish.level }} · {{ dish.baseServings }} أفراد ·
        {{ dish.active ? 'ظاهرة في التطبيق' : 'مخفية من التطبيق' }}
      </p>
      <app-dish-recipe [dish]="dish" />
    </mat-dialog-content>
    <mat-dialog-actions align="end">
      <button matButton mat-dialog-close>اقفل</button>
      <a matButton="filled" [routerLink]="['/dishes', dish.id]" mat-dialog-close>
        <mat-icon>edit</mat-icon> تعديل
      </a>
    </mat-dialog-actions>
  `,
  styles: `
    .photo { display: block; width: 100%; aspect-ratio: 16 / 9; object-fit: cover; border-radius: 16px; }
  `,
})
export class DishViewDialog {
  protected readonly dish = inject<Dish>(MAT_DIALOG_DATA);
  protected readonly photo = signal(this.dish.heroImage ?? this.dish.cardImage);

  constructor() {
    // No photo of its own: show the library photo the app uses, if there is one.
    if (!this.photo()) {
      inject(AdminApi)
        .appDish(this.dish.id)
        .subscribe({
          next: (d) => this.photo.set(d.heroImage ?? d.cardImage),
          error: () => {}, // hidden dishes aren't in the app: no photo then
        });
    }
  }
}
