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
import { forkJoin } from 'rxjs';

import { AdminAiDish, AiDishStatus, Dish, MEAL_LABEL, MOOD_LABEL } from '../../core/models';
import { AiDishDialog } from '../ai-dishes/ai-dish-dialog';
import { ConfirmDialog, ConfirmData } from '../../shared/confirm-dialog';
import { DishFilters } from '../../shared/dish-filters';
import { DishListState } from '../../shared/dish-list-state';
import { DishPager } from '../../shared/dish-pager';
import { DishViewDialog } from './dish-view-dialog';

/**
 * A row of the table: one of our own dishes, or an AI dish that was approved
 * (TRUSTED). Both are shown in the app, so both are listed here.
 */
interface Row {
  dish: Dish;
  /** Set for AI dishes; they are edited from the AI page. */
  ai?: AdminAiDish;
  active: boolean;
}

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
    DishFilters,
    DishPager,
  ],
  template: `
    <div class="page-header">
      <div>
        <h1>الأكلات</h1>
        <div class="sub">
          {{ rows().length }} أكلة · {{ activeCount() }} ظاهرة في التطبيق
          @if (aiCount()) {
            · منهم {{ aiCount() }} من الذكاء الاصطناعي
          }
        </div>
      </div>
      <span class="grow"></span>
      <mat-form-field appearance="outline" subscriptSizing="dynamic" class="search">
        <mat-icon matPrefix>search</mat-icon>
        <input
          matInput
          placeholder="دوّر بالاسم أو مكون"
          [ngModel]="state.query()"
          (ngModelChange)="state.setQuery($event)"
          aria-label="دوّر في الأكلات"
        />
      </mat-form-field>
      <a matButton="filled" routerLink="/dishes/new"><mat-icon>add</mat-icon> أكلة جديدة</a>
    </div>

    <app-dish-filters [state]="state" />

    @if (loading()) {
      <mat-progress-bar mode="indeterminate" />
    }

    <div class="table-wrap">
      <table mat-table [dataSource]="paged()">
        <ng-container matColumnDef="name">
          <th mat-header-cell *matHeaderCellDef>الأكلة</th>
          <td mat-cell *matCellDef="let r">
            @if (r.ai) {
              <button class="name" (click)="openAi(r)" [attr.aria-label]="'عرض ' + r.dish.name">
                <span class="swatch" [style.background]="r.dish.cardColor"></span>
                <span>
                  <strong>{{ r.dish.name }} <span class="tag ai">ذكاء اصطناعي</span></strong>
                  <span class="muted small">{{ r.dish.subtitle }}</span>
                </span>
              </button>
            } @else {
              <a class="name" [routerLink]="['/dishes', r.dish.id]">
                <span class="swatch" [style.background]="r.dish.cardColor"></span>
                <span>
                  <strong>{{ r.dish.name }}</strong>
                  <span class="muted small">{{ r.dish.subtitle }}</span>
                </span>
              </a>
            }
          </td>
        </ng-container>

        <ng-container matColumnDef="meals">
          <th mat-header-cell *matHeaderCellDef>الوجبات</th>
          <td mat-cell *matCellDef="let r">
            @for (m of r.dish.meals; track m) {
              <span class="tag lime">{{ mealLabel[m] }}</span>
            }
          </td>
        </ng-container>

        <ng-container matColumnDef="moods">
          <th mat-header-cell *matHeaderCellDef>المود</th>
          <td mat-cell *matCellDef="let r">
            @for (m of r.dish.moods; track m) {
              <span class="tag">{{ moodLabel[m] }}</span>
            }
          </td>
        </ng-container>

        <ng-container matColumnDef="info">
          <th mat-header-cell *matHeaderCellDef>التفاصيل</th>
          <td mat-cell *matCellDef="let r" class="muted">
            {{ r.dish.minutes }} د · {{ r.dish.ingredients.length }} مكون · {{ r.dish.steps.length }} خطوة
          </td>
        </ng-container>

        <ng-container matColumnDef="active">
          <th mat-header-cell *matHeaderCellDef>ظاهرة</th>
          <td mat-cell *matCellDef="let r">
            <mat-slide-toggle
              [checked]="r.active"
              (change)="toggleActive(r, $event)"
              [matTooltip]="r.active ? 'ظاهرة في التطبيق' : 'مخفية من التطبيق'"
              [attr.aria-label]="'إظهار ' + r.dish.name"
            />
          </td>
        </ng-container>

        <ng-container matColumnDef="actions">
          <th mat-header-cell *matHeaderCellDef></th>
          <td mat-cell *matCellDef="let r" class="actions">
            <button matIconButton (click)="view(r)" matTooltip="عرض" [attr.aria-label]="'عرض ' + r.dish.name">
              <mat-icon>visibility</mat-icon>
            </button>
            @if (!r.ai) {
              <a matIconButton [routerLink]="['/dishes', r.dish.id]" matTooltip="تعديل" aria-label="تعديل">
                <mat-icon>edit</mat-icon>
              </a>
            }
            <button matIconButton (click)="remove(r)" matTooltip="مسح" aria-label="مسح">
              <mat-icon>delete_outline</mat-icon>
            </button>
          </td>
        </ng-container>

        <tr mat-header-row *matHeaderRowDef="columns"></tr>
        <tr mat-row *matRowDef="let row; columns: columns" [class.hidden-row]="!row.active"></tr>
        <tr class="mat-row" *matNoDataRow>
          <td class="mat-cell empty" [attr.colspan]="columns.length">
            {{ loading() ? 'بنحمّل…' : state.hasFilters() ? 'مفيش أكلات بالبحث أو الفلاتر دي' : 'مفيش أكلات لسه' }}
          </td>
        </tr>
      </table>
    </div>
    <app-dish-pager [state]="state" [total]="filtered().length" />
  `,
  styles: `
    .search { width: 240px; }
    .name {
      display: flex; align-items: center; gap: 12px; color: inherit; text-decoration: none;
      background: none; border: 0; padding: 0; font: inherit; text-align: start; cursor: pointer;
    }
    .tag.ai { font-size: 11px; font-weight: 500; margin-inline-start: 6px; vertical-align: middle; }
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

  protected readonly rows = signal<Row[]>([]);
  protected readonly loading = signal(true);
  protected readonly state = inject(DishListState);
  protected readonly activeCount = computed(() => this.rows().filter((r) => r.active).length);
  protected readonly aiCount = computed(() => this.rows().filter((r) => r.ai).length);
  protected readonly filtered = computed(() => this.rows().filter((r) => this.state.matches(r.dish)));
  protected readonly paged = computed(() => this.state.slice(this.filtered()));

  constructor() {
    this.load();
  }

  private load(): void {
    this.loading.set(true);
    forkJoin({ dishes: this.api.dishes(), ai: this.api.aiDishes('TRUSTED') }).subscribe({
      next: ({ dishes, ai }) => {
        this.rows.set([
          ...dishes.map((dish) => ({ dish, active: dish.active })),
          ...ai.map((a) => ({ dish: a.dish, ai: a, active: true })),
        ]);
        this.loading.set(false);
      },
      error: (e: unknown) => {
        this.loading.set(false);
        this.snack.open(errorMessage(e), 'تمام', { duration: 5000 });
      },
    });
  }

  private replace(row: Row, next: Row): void {
    this.rows.update((list) => list.map((r) => (r === row ? next : r)));
  }

  toggleActive(row: Row, event: MatSlideToggleChange): void {
    const name = row.dish.name;
    const done = (active: boolean) =>
      this.snack.open(active ? `"${name}" ظاهرة في التطبيق` : `"${name}" اتخفت من التطبيق`, undefined, {
        duration: 2500,
      });
    const failed = (e: unknown) => {
      event.source.checked = !event.checked;
      this.snack.open(errorMessage(e), 'تمام', { duration: 5000 });
    };

    if (row.ai) {
      // AI dishes: shown = TRUSTED, hidden = HIDDEN (still on the AI page under "مخفية").
      const status: AiDishStatus = event.checked ? 'TRUSTED' : 'HIDDEN';
      this.api.setAiDishStatus(row.ai.id, status).subscribe({
        next: () => {
          this.replace(row, { ...row, ai: { ...row.ai!, status, adminLocked: true }, active: event.checked });
          done(event.checked);
        },
        error: failed,
      });
      return;
    }
    this.api.setDishActive(row.dish.id, event.checked).subscribe({
      next: (updated) => {
        this.replace(row, { dish: updated, active: updated.active });
        done(updated.active);
      },
      error: failed,
    });
  }

  /** The dish in a read-only window (AI dishes open their own review window). */
  view(row: Row): void {
    if (row.ai) this.openAi(row);
    else this.dialog.open(DishViewDialog, { data: row.dish, width: '620px' });
  }

  /** Full recipe of an approved AI dish; the dialog can also change its status. */
  openAi(row: Row): void {
    if (!row.ai) return;
    this.dialog
      .open<AiDishDialog, AdminAiDish, AiDishStatus>(AiDishDialog, { data: row.ai, width: '620px' })
      .afterClosed()
      .subscribe((status) => {
        if (!status || !row.ai || status === row.ai.status) return;
        this.api.setAiDishStatus(row.ai.id, status).subscribe({
          next: () => {
            if (status === 'TRUSTED' || status === 'HIDDEN') {
              this.replace(row, {
                ...row,
                ai: { ...row.ai!, status, adminLocked: true },
                active: status === 'TRUSTED',
              });
            } else {
              // Rejected or back to automatic rules: no longer shown to everyone.
              this.rows.update((list) => list.filter((r) => r !== row));
            }
            this.snack.open('اتحفظت', undefined, { duration: 2500 });
          },
          error: (e: unknown) => this.snack.open(errorMessage(e), 'تمام', { duration: 5000 }),
        });
      });
  }

  remove(row: Row): void {
    const data: ConfirmData = row.ai
      ? {
          title: `مسح "${row.dish.name}"؟`,
          message:
            'دي أكلة من الذكاء الاصطناعي. هتتمسح هي وتقييماتها، ولو اتقترحت تاني هتتحفظ من جديد. ' +
            'لو عايز تمنعها خالص، ارفضها من صفحة الذكاء الاصطناعي.',
          confirm: 'مسح',
          danger: true,
        }
      : {
          title: `مسح "${row.dish.name}"؟`,
          message: 'الأكلة هتتمسح نهائيًا من التطبيق. لو عايز تخفيها بس، اقفل "ظاهرة" بدل المسح.',
          confirm: 'مسح',
          danger: true,
        };
    this.dialog
      .open(ConfirmDialog, { data, width: '420px' })
      .afterClosed()
      .subscribe((ok?: boolean) => {
        if (!ok) return;
        const request = row.ai ? this.api.deleteAiDish(row.ai.id) : this.api.deleteDish(row.dish.id);
        request.subscribe({
          next: () => {
            this.rows.update((list) => list.filter((r) => r !== row));
            this.snack.open('اتمسحت', undefined, { duration: 2500 });
          },
          error: (e: unknown) => this.snack.open(errorMessage(e), 'تمام', { duration: 5000 }),
        });
      });
  }
}
