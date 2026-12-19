import { DatePipe } from '@angular/common';
import { Component, computed, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { MatButtonModule } from '@angular/material/button';
import { MatButtonToggleModule } from '@angular/material/button-toggle';
import { MatDialog } from '@angular/material/dialog';
import { MatFormFieldModule } from '@angular/material/form-field';
import { MatIconModule } from '@angular/material/icon';
import { MatInputModule } from '@angular/material/input';
import { MatMenuModule } from '@angular/material/menu';
import { MatProgressBarModule } from '@angular/material/progress-bar';
import { MatSnackBar } from '@angular/material/snack-bar';
import { MatTableModule } from '@angular/material/table';
import { MatTooltipModule } from '@angular/material/tooltip';

import { AdminApi } from '../../core/admin-api.service';
import { errorMessage } from '../../core/errors';
import { AI_STATUS_LABEL, AdminAiDish, AiDishStatus } from '../../core/models';
import { ConfirmData, ConfirmDialog } from '../../shared/confirm-dialog';
import { DishFilters } from '../../shared/dish-filters';
import { AiDishListState } from '../../shared/dish-list-state';
import { DishPager } from '../../shared/dish-pager';
import { AiDishDialog } from './ai-dish-dialog';
import { SameAsDialog } from './same-as-dialog';

type Filter = AiDishStatus | 'ALL' | 'IN_CATALOG';

/**
 * Dishes written by the AI. Users who cook one to the end and like it make it
 * TRUSTED automatically; here the admin can approve, reject or hide any of them.
 */
@Component({
  selector: 'app-ai-dish-list',
  imports: [
    DatePipe,
    FormsModule,
    MatFormFieldModule,
    MatInputModule,
    MatTableModule,
    MatButtonModule,
    MatButtonToggleModule,
    MatIconModule,
    MatMenuModule,
    MatTooltipModule,
    MatProgressBarModule,
    DishFilters,
    DishPager,
  ],
  template: `
    <div class="page-header">
      <div>
        <h1>أكلات الذكاء الاصطناعي</h1>
        <div class="sub">
          بتتحفظ تلقائي من اقتراحات الـ AI · بتبقى "موثوقة" لما الناس تطبخها للآخر وتعجبهم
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
          aria-label="دوّر في أكلات الذكاء الاصطناعي"
        />
      </mat-form-field>
      <mat-button-toggle-group
        [value]="state.status()"
        (change)="state.setStatus($event.value)"
        aria-label="فلتر الحالة"
        hideSingleSelectionIndicator
      >
        @for (f of filters; track f.value) {
          <mat-button-toggle [value]="f.value">
            {{ f.label }}
            @if (counts()[f.value]; as n) {
              <span class="count">{{ n }}</span>
            }
          </mat-button-toggle>
        }
      </mat-button-toggle-group>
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
            <button class="name" (click)="open(r)" [attr.aria-label]="'عرض ' + r.dish.name">
              <span class="swatch" [style.background]="r.dish.cardColor"></span>
              <span>
                <strong>{{ r.dish.name }}</strong>
                @if (r.notEgyptian && r.status === 'REJECTED') {
                  <span
                    class="tag foreign"
                    matTooltip="الفحص التلقائي لقاها مش أكلة بيت مصرية فرفضها. لو غلط، رجّعها للقواعد التلقائية أو وثّقها"
                    >مش مصرية</span
                  >
                }
                @if (r.inCatalog) {
                  <span class="tag own" matTooltip="عندنا وصفة بنفس الاسم في الأكلات، والتطبيق بيعرض وصفتنا"
                    >موجودة في الأكلات</span
                  >
                }
                <span class="muted small">
                  {{ r.dish.subtitle }} · {{ r.dish.ingredients.length }} مكون ·
                  {{ r.dish.steps.length }} خطوة
                </span>
              </span>
            </button>
          </td>
        </ng-container>

        <ng-container matColumnDef="status">
          <th mat-header-cell *matHeaderCellDef>الحالة</th>
          <td mat-cell *matCellDef="let r">
            <span class="tag status" [class]="r.status.toLowerCase()">{{ statusLabel[r.status] }}</span>
            @if (r.adminLocked) {
              <mat-icon class="lock" matTooltip="انت اللي اخترت الحالة دي: القواعد التلقائية مش هتغيّرها">
                lock
              </mat-icon>
            }
          </td>
        </ng-container>

        <ng-container matColumnDef="usage">
          <th mat-header-cell *matHeaderCellDef>الاستخدام</th>
          <td mat-cell *matCellDef="let r" class="usage">
            <span matTooltip="عدد مرات الاقتراح"><mat-icon>auto_awesome</mat-icon>{{ r.timesSuggested }}</span>
            <span matTooltip="أجهزة طبختها للآخر"><mat-icon>skillet</mat-icon>{{ r.completions }}</span>
            <span matTooltip="نجحت معاهم" class="up">👍 {{ r.likes }}</span>
            <span matTooltip="منفعتش" class="down">👎 {{ r.dislikes }}</span>
          </td>
        </ng-container>

        <ng-container matColumnDef="source">
          <th mat-header-cell *matHeaderCellDef>المصدر</th>
          <td mat-cell *matCellDef="let r" class="muted">
            {{ r.provider }}<br />
            <span class="small">{{ r.createdAt | date: 'd/M/yyyy' }}</span>
          </td>
        </ng-container>

        <ng-container matColumnDef="actions">
          <th mat-header-cell *matHeaderCellDef></th>
          <td mat-cell *matCellDef="let r" class="actions">
            <button matIconButton (click)="open(r)" matTooltip="عرض" [attr.aria-label]="'عرض ' + r.dish.name">
              <mat-icon>visibility</mat-icon>
            </button>
            @if (r.status !== 'TRUSTED') {
              <button matIconButton (click)="setStatus(r, 'TRUSTED')" matTooltip="وافق واعرضها للكل" aria-label="وافق">
                <mat-icon>verified</mat-icon>
              </button>
            }
            <button matIconButton [matMenuTriggerFor]="menu" aria-label="المزيد">
              <mat-icon>more_vert</mat-icon>
            </button>
            <mat-menu #menu="matMenu">
              @if (r.status !== 'REJECTED') {
                <button mat-menu-item (click)="setStatus(r, 'REJECTED')"><mat-icon>thumb_down</mat-icon> ارفض</button>
              }
              @if (r.status !== 'HIDDEN') {
                <button mat-menu-item (click)="setStatus(r, 'HIDDEN')"><mat-icon>visibility_off</mat-icon> اخفي</button>
              }
              @if (r.adminLocked) {
                <button mat-menu-item (click)="setStatus(r, 'PENDING')">
                  <mat-icon>lock_open</mat-icon> رجّعها للقواعد التلقائية
                </button>
              }
              <button mat-menu-item (click)="sameAs(r)"><mat-icon>link</mat-icon> دي نفس أكلة…</button>
              <button mat-menu-item (click)="remove(r)"><mat-icon>delete_outline</mat-icon> امسح</button>
            </mat-menu>
          </td>
        </ng-container>

        <tr mat-header-row *matHeaderRowDef="columns"></tr>
        <tr mat-row *matRowDef="let row; columns: columns"></tr>
        <tr class="mat-row" *matNoDataRow>
          <td class="mat-cell empty" [attr.colspan]="columns.length">
            @if (loading()) {
              بنحمّل…
            } @else if (state.hasFilters()) {
              مفيش أكلات بالبحث أو الفلاتر دي
            } @else {
              مفيش أكلات هنا لسه. هتظهر أول ما حد يستخدم ✨ في التطبيق.
            }
          </td>
        </tr>
      </table>
    </div>
    <app-dish-pager [state]="state" [total]="filtered().length" />
  `,
  styles: `
    .search { width: 240px; }
    mat-button-toggle-group { max-width: 100%; overflow-x: auto; } /* phones: swipe the tabs */
    .count {
      margin-inline-start: 6px; font-size: 12px; padding: 0 7px; border-radius: 10px;
      background: var(--mat-sys-surface-container-highest);
    }
    .name {
      display: flex; align-items: center; gap: 12px; color: inherit; text-align: start;
      background: none; border: 0; padding: 0; font: inherit; cursor: pointer;
    }
    .name strong { display: block; }
    .small { font-size: 12px; }
    .swatch { width: 36px; height: 36px; border-radius: 12px; flex-shrink: 0; }
    .status.pending { background: #fff1c7; color: #6b4e00; }
    .status.trusted { background: var(--brand-lime); color: #0c0c0e; }
    .status.rejected { background: #ffd9cf; color: #8a2a12; }
    .tag.foreign { margin-inline-start: 8px; background: #ffe7c2; color: #7a4300; }
    .tag.own { margin-inline-start: 8px; background: #e3ecff; color: #1d3f8a; }
    .status.hidden { background: var(--mat-sys-surface-container-highest); }
    .lock { font-size: 16px; width: 16px; height: 16px; vertical-align: middle; margin-inline-start: 4px; }
    .usage { white-space: nowrap; }
    .usage span { display: inline-flex; align-items: center; gap: 3px; margin-inline-end: 12px; }
    .usage mat-icon { font-size: 16px; width: 16px; height: 16px; color: var(--mat-sys-on-surface-variant); }
    .actions { white-space: nowrap; text-align: end; }
    .empty { padding: 32px; text-align: center; color: var(--mat-sys-on-surface-variant); }
  `,
})
export class AiDishListPage {
  private readonly api = inject(AdminApi);
  private readonly dialog = inject(MatDialog);
  private readonly snack = inject(MatSnackBar);

  protected readonly columns = ['name', 'status', 'usage', 'source', 'actions'];
  protected readonly statusLabel: Record<string, string> = AI_STATUS_LABEL;
  protected readonly filters: { value: Filter; label: string }[] = [
    { value: 'PENDING', label: 'مستنية' },
    { value: 'TRUSTED', label: 'موثوقة' },
    { value: 'REJECTED', label: 'مرفوضة' },
    { value: 'HIDDEN', label: 'مخفية' },
    { value: 'ALL', label: 'الكل' },
    { value: 'IN_CATALOG', label: 'موجودة في الأكلات' },
  ];

  protected readonly rows = signal<AdminAiDish[]>([]);
  protected readonly loading = signal(true);
  protected readonly state = inject(AiDishListState);
  /** Rows matching the search, meal and mood, in any status. */
  private readonly matching = computed(() => this.rows().filter((r) => this.state.matches(r.dish)));
  /** AI dishes we already have as our own recipe: only under "موجودة في الأكلات". */
  private readonly own = computed(() => this.matching().filter((r) => r.inCatalog));
  private readonly others = computed(() => this.matching().filter((r) => !r.inCatalog));
  protected readonly filtered = computed(() => {
    const status = this.state.status();
    if (status === 'IN_CATALOG') return this.own();
    return status === 'ALL' ? this.others() : this.others().filter((r) => r.status === status);
  });
  protected readonly paged = computed(() => this.state.slice(this.filtered()));
  /** Counts follow the search and filters, so the tabs show where the matches are. */
  protected readonly counts = computed(() => {
    const c: Record<string, number> = { ALL: this.others().length, IN_CATALOG: this.own().length };
    for (const r of this.others()) c[r.status] = (c[r.status] ?? 0) + 1;
    return c;
  });

  constructor() {
    this.load();
  }

  private load(): void {
    this.loading.set(true);
    this.api.aiDishes().subscribe({
      next: (list) => {
        this.rows.set(list);
        this.loading.set(false);
      },
      error: (e: unknown) => {
        this.loading.set(false);
        this.snack.open(errorMessage(e), 'تمام', { duration: 5000 });
      },
    });
  }

  protected open(row: AdminAiDish): void {
    this.dialog
      .open<AiDishDialog, AdminAiDish, AiDishStatus>(AiDishDialog, { data: row, width: '620px' })
      .afterClosed()
      .subscribe((status) => {
        if (status) this.setStatus(row, status);
      });
  }

  protected setStatus(row: AdminAiDish, status: AiDishStatus): void {
    this.api.setAiDishStatus(row.id, status).subscribe({
      next: () => {
        this.rows.update((list) =>
          list.map((r) =>
            r.id === row.id ? { ...r, status, adminLocked: status !== 'PENDING' } : r,
          ),
        );
        const msg: Record<AiDishStatus, string> = {
          TRUSTED: `"${row.dish.name}" بقت موثوقة وهتظهر للكل في التطبيق وفي صفحة الأكلات`,
          REJECTED: `"${row.dish.name}" اترفضت ومش هتتقترح تاني`,
          HIDDEN: `"${row.dish.name}" اتخفت`,
          PENDING: `"${row.dish.name}" رجعت للقواعد التلقائية`,
        };
        this.snack.open(msg[status], undefined, { duration: 3000 });
      },
      error: (e: unknown) => this.snack.open(errorMessage(e), 'تمام', { duration: 5000 }),
    });
  }

  protected remove(row: AdminAiDish): void {
    const data: ConfirmData = {
      title: `مسح "${row.dish.name}"؟`,
      message:
        'هتتمسح هي وتقييماتها. لو الـ AI اقترحها تاني هتتحفظ من جديد. لو عايز تمنعها خالص، استخدم "ارفض".',
      confirm: 'مسح',
      danger: true,
    };
    this.dialog
      .open(ConfirmDialog, { data })
      .afterClosed()
      .subscribe((ok) => {
        if (!ok) return;
        this.api.deleteAiDish(row.id).subscribe({
          next: () => {
            this.rows.update((list) => list.filter((r) => r.id !== row.id));
            this.snack.open('اتمسحت', undefined, { duration: 2500 });
          },
          error: (e: unknown) => this.snack.open(errorMessage(e), 'تمام', { duration: 5000 }),
        });
      });
  }

  /** "دي نفس أكلة…": link it to one of our dishes, then show it as hidden. */
  protected sameAs(row: AdminAiDish): void {
    this.dialog
      .open(SameAsDialog, { data: { dish: row }, width: '520px' })
      .afterClosed()
      .subscribe((dishId?: string) => {
        if (!dishId) return;
        this.api.sameAsAiDish(row.id, dishId).subscribe({
          next: () => {
            this.rows.update((list) =>
              list.map((r) =>
                r.id === row.id ? { ...r, status: 'HIDDEN' as AiDishStatus, adminLocked: true, inCatalog: true } : r,
              ),
            );
            this.snack.open(`«${row.dish.name}» بقت اسم تاني للأكلة، والتطبيق هيعرض وصفتنا`, undefined, {
              duration: 3500,
            });
          },
          error: (e: unknown) => this.snack.open(errorMessage(e), 'تمام', { duration: 5000 }),
        });
      });
  }

}
