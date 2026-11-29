import { Component, computed, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { MatButtonModule } from '@angular/material/button';
import { MatDialog } from '@angular/material/dialog';
import { MatFormFieldModule } from '@angular/material/form-field';
import { MatIconModule } from '@angular/material/icon';
import { MatInputModule } from '@angular/material/input';
import { MatProgressBarModule } from '@angular/material/progress-bar';
import { MatSlideToggleChange, MatSlideToggleModule } from '@angular/material/slide-toggle';
import { MatSnackBar } from '@angular/material/snack-bar';
import { MatTableModule } from '@angular/material/table';
import { MatTooltipModule } from '@angular/material/tooltip';
import { RouterLink } from '@angular/router';

import { AdminApi } from '../../core/admin-api.service';
import { errorMessage } from '../../core/errors';
import { Dish, MEAL_LABEL, MOOD_LABEL } from '../../core/models';
import { ConfirmDialog, ConfirmData } from '../../shared/confirm-dialog';

@Component({
  selector: 'app-dish-list',
  imports: [
    FormsModule,
    RouterLink,
    MatTableModule,
    MatButtonModule,
    MatIconModule,
    MatFormFieldModule,
    MatInputModule,
    MatSlideToggleModule,
    MatTooltipModule,
    MatProgressBarModule,
  ],
  template: `
    <div class="page-header">
      <div>
        <h1>الأكلات</h1>
        <div class="sub">{{ dishes().length }} أكلة · {{ activeCount() }} ظاهرة في التطبيق</div>
      </div>
      <span class="grow"></span>
      <mat-form-field appearance="outline" subscriptSizing="dynamic" class="search">
        <mat-icon matPrefix>search</mat-icon>
        <input matInput placeholder="دوّر بالاسم" [ngModel]="query()" (ngModelChange)="query.set($event)" />
      </mat-form-field>
      <a matButton="filled" routerLink="/dishes/new"><mat-icon>add</mat-icon> أكلة جديدة</a>
    </div>

    @if (loading()) {
      <mat-progress-bar mode="indeterminate" />
    }

    <div class="table-wrap">
      <table mat-table [dataSource]="filtered()">
        <ng-container matColumnDef="name">
          <th mat-header-cell *matHeaderCellDef>الأكلة</th>
          <td mat-cell *matCellDef="let d">
            <a class="name" [routerLink]="['/dishes', d.id]">
              <span class="swatch" [style.background]="d.cardColor"></span>
              <span>
                <strong>{{ d.name }}</strong>
                <span class="muted small">{{ d.subtitle }} · {{ d.id }}</span>
              </span>
            </a>
          </td>
        </ng-container>

        <ng-container matColumnDef="meals">
          <th mat-header-cell *matHeaderCellDef>الوجبات</th>
          <td mat-cell *matCellDef="let d">
            @for (m of d.meals; track m) {
              <span class="tag lime">{{ mealLabel[m] }}</span>
            }
          </td>
        </ng-container>

        <ng-container matColumnDef="moods">
          <th mat-header-cell *matHeaderCellDef>المود</th>
          <td mat-cell *matCellDef="let d">
            @for (m of d.moods; track m) {
              <span class="tag">{{ moodLabel[m] }}</span>
            }
          </td>
        </ng-container>

        <ng-container matColumnDef="info">
          <th mat-header-cell *matHeaderCellDef>التفاصيل</th>
          <td mat-cell *matCellDef="let d" class="muted">
            {{ d.minutes }} د · {{ d.ingredients.length }} مكون · {{ d.steps.length }} خطوة
          </td>
        </ng-container>

        <ng-container matColumnDef="active">
          <th mat-header-cell *matHeaderCellDef>ظاهرة</th>
          <td mat-cell *matCellDef="let d">
            <mat-slide-toggle
              [checked]="d.active"
              (change)="toggleActive(d, $event)"
              [matTooltip]="d.active ? 'ظاهرة في التطبيق' : 'مخفية من التطبيق'"
              [attr.aria-label]="'إظهار ' + d.name"
            />
          </td>
        </ng-container>

        <ng-container matColumnDef="actions">
          <th mat-header-cell *matHeaderCellDef></th>
          <td mat-cell *matCellDef="let d" class="actions">
            <a matIconButton [routerLink]="['/dishes', d.id]" matTooltip="تعديل" aria-label="تعديل">
              <mat-icon>edit</mat-icon>
            </a>
            <button matIconButton (click)="remove(d)" matTooltip="مسح" aria-label="مسح">
              <mat-icon>delete_outline</mat-icon>
            </button>
          </td>
        </ng-container>

        <tr mat-header-row *matHeaderRowDef="columns"></tr>
        <tr mat-row *matRowDef="let row; columns: columns" [class.hidden-row]="!row.active"></tr>
        <tr class="mat-row" *matNoDataRow>
          <td class="mat-cell empty" [attr.colspan]="columns.length">
            {{ loading() ? 'بنحمّل…' : 'مفيش أكلات بالاسم ده' }}
          </td>
        </tr>
      </table>
    </div>
  `,
  styles: `
    .search { width: 240px; }
    .name { display: flex; align-items: center; gap: 12px; color: inherit; text-decoration: none; }
    .name strong { display: block; }
    .small { font-size: 12px; }
    .swatch { width: 36px; height: 36px; border-radius: 12px; flex-shrink: 0; }
    .actions { white-space: nowrap; text-align: end; }
    .hidden-row { opacity: .55; }
    .empty { padding: 32px; text-align: center; color: var(--mat-sys-on-surface-variant); }
  `,
})
export class DishListPage {
  private readonly api = inject(AdminApi);
  private readonly dialog = inject(MatDialog);
  private readonly snack = inject(MatSnackBar);

  protected readonly columns = ['name', 'meals', 'moods', 'info', 'active', 'actions'];
  // Cells get untyped rows from mat-table, so index by plain string.
  protected readonly mealLabel: Record<string, string> = MEAL_LABEL;
  protected readonly moodLabel: Record<string, string> = MOOD_LABEL;

  protected readonly dishes = signal<Dish[]>([]);
  protected readonly loading = signal(true);
  protected readonly query = signal('');
  protected readonly activeCount = computed(() => this.dishes().filter((d) => d.active).length);
  protected readonly filtered = computed(() => {
    const q = this.query().trim();
    return q
      ? this.dishes().filter((d) => d.name.includes(q) || d.id.includes(q.toLowerCase()))
      : this.dishes();
  });

  constructor() {
    this.load();
  }

  private load(): void {
    this.loading.set(true);
    this.api.dishes().subscribe({
      next: (list) => {
        this.dishes.set(list);
        this.loading.set(false);
      },
      error: (e: unknown) => {
        this.loading.set(false);
        this.snack.open(errorMessage(e), 'تمام', { duration: 5000 });
      },
    });
  }

  toggleActive(dish: Dish, event: MatSlideToggleChange): void {
    this.api.setDishActive(dish.id, event.checked).subscribe({
      next: (updated) => {
        this.dishes.update((list) => list.map((d) => (d.id === updated.id ? updated : d)));
        this.snack.open(
          updated.active ? `"${updated.name}" ظاهرة في التطبيق` : `"${updated.name}" اتخفت من التطبيق`,
          undefined,
          { duration: 2500 },
        );
      },
      error: (e: unknown) => {
        event.source.checked = !event.checked;
        this.snack.open(errorMessage(e), 'تمام', { duration: 5000 });
      },
    });
  }

  remove(dish: Dish): void {
    const data: ConfirmData = {
      title: `مسح "${dish.name}"؟`,
      message: 'الأكلة هتتمسح نهائيًا من التطبيق. لو عايز تخفيها بس، اقفل "ظاهرة" بدل المسح.',
      confirm: 'مسح',
      danger: true,
    };
    this.dialog
      .open(ConfirmDialog, { data, width: '420px' })
      .afterClosed()
      .subscribe((ok?: boolean) => {
        if (!ok) return;
        this.api.deleteDish(dish.id).subscribe({
          next: () => {
            this.dishes.update((list) => list.filter((d) => d.id !== dish.id));
            this.snack.open('اتمسحت', undefined, { duration: 2500 });
          },
          error: (e: unknown) => this.snack.open(errorMessage(e), 'تمام', { duration: 5000 }),
        });
      });
  }
}
