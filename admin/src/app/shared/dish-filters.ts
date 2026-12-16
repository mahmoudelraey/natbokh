import { Component, input } from '@angular/core';
import { MatButtonModule } from '@angular/material/button';
import { MatFormFieldModule } from '@angular/material/form-field';
import { MatIconModule } from '@angular/material/icon';
import { MatSelectModule } from '@angular/material/select';

import { MEALS, MOODS } from '../core/models';
import { DishFilterState } from './dish-list-state';

/** Meal and mood filters above a dishes table. */
@Component({
  selector: 'app-dish-filters',
  imports: [MatButtonModule, MatFormFieldModule, MatIconModule, MatSelectModule],
  template: `
    <mat-form-field appearance="outline" subscriptSizing="dynamic">
      <mat-label>نوع الوجبة</mat-label>
      <mat-select [value]="state().meal()" (selectionChange)="state().setMeal($event.value)">
        <mat-option [value]="null">كل الوجبات</mat-option>
        @for (m of meals; track m.value) {
          <mat-option [value]="m.value">{{ m.label }}</mat-option>
        }
      </mat-select>
    </mat-form-field>
    <mat-form-field appearance="outline" subscriptSizing="dynamic">
      <mat-label>المود</mat-label>
      <mat-select [value]="state().mood()" (selectionChange)="state().setMood($event.value)">
        <mat-option [value]="null">كل المودات</mat-option>
        @for (m of moods; track m.value) {
          <mat-option [value]="m.value">{{ m.label }}</mat-option>
        }
      </mat-select>
    </mat-form-field>
    @if (state().hasFilters()) {
      <button matButton (click)="state().clear()"><mat-icon>close</mat-icon> امسح الفلاتر</button>
    }
  `,
  styles: `
    :host { display: flex; flex-wrap: wrap; align-items: center; gap: 12px; margin-bottom: 16px; }
    mat-form-field { flex: 1 1 140px; max-width: 180px; }
  `,
})
export class DishFilters {
  readonly state = input.required<DishFilterState>();
  protected readonly meals = MEALS;
  protected readonly moods = MOODS;
}
