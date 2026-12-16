import { Component, computed, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { MatButtonModule } from '@angular/material/button';
import { MatDialog } from '@angular/material/dialog';
import { MatFormFieldModule } from '@angular/material/form-field';
import { MatIconModule } from '@angular/material/icon';
import { MatInputModule } from '@angular/material/input';
import { MatProgressBarModule } from '@angular/material/progress-bar';
import { MatSnackBar } from '@angular/material/snack-bar';
import { MatTableModule } from '@angular/material/table';
import { MatTooltipModule } from '@angular/material/tooltip';

import { AdminApi } from '../../core/admin-api.service';
import { errorMessage } from '../../core/errors';
import { AdminIngredient, CATEGORY_LABEL } from '../../core/models';
import { ConfirmDialog, ConfirmData } from '../../shared/confirm-dialog';
import { matchesQuery } from '../../shared/search';
import { CategoryImages } from './category-images';
import { IngredientDialog, IngredientDialogData } from './ingredient-dialog';
import { IngredientViewDialog } from './ingredient-view-dialog';

@Component({
  selector: 'app-ingredient-list',
  imports: [
    FormsModule,
    MatTableModule,
    MatButtonModule,
    MatIconModule,
    MatFormFieldModule,
    MatInputModule,
    MatTooltipModule,
    MatProgressBarModule,
    CategoryImages,
  ],
  template: `
    <div class="page-header">
      <div>
        <h1>المكونات</h1>
        <div class="sub">
          {{ chipsCount() }} اختيار في الرئيسية · {{ staplesCount() }} أساسي (مش بيتحسب ناقص)
        </div>
      </div>
      <span class="grow"></span>
      <mat-form-field appearance="outline" subscriptSizing="dynamic" class="search">
        <mat-icon matPrefix>search</mat-icon>
        <input matInput placeholder="دوّر بالاسم أو القسم" [ngModel]="query()" (ngModelChange)="query.set($event)" />
      </mat-form-field>
      <button matButton="filled" (click)="edit(null)"><mat-icon>add</mat-icon> مكون جديد</button>
    </div>

    <app-category-images />

    @if (loading()) {
      <mat-progress-bar mode="indeterminate" />
    }

    <div class="table-wrap">
      <table mat-table [dataSource]="filtered()">
        <ng-container matColumnDef="name">
          <th mat-header-cell *matHeaderCellDef>المكون</th>
          <td mat-cell *matCellDef="let i">
            @if (i.image) {
              <img class="thumb" [src]="i.image" alt="" />
            } @else {
              <span class="emoji">{{ i.emoji || '•' }}</span>
            }
            <strong>{{ i.name }}</strong>
          </td>
        </ng-container>

        <ng-container matColumnDef="category">
          <th mat-header-cell *matHeaderCellDef>القسم</th>
          <td mat-cell *matCellDef="let i">
            @if (i.category) {
              <span class="tag">{{ categoryLabel[i.category] }}</span>
            } @else {
              <span class="muted">—</span>
            }
          </td>
        </ng-container>

        <ng-container matColumnDef="aliases">
          <th mat-header-cell *matHeaderCellDef>أسماء تانية</th>
          <td mat-cell *matCellDef="let i" class="muted">{{ i.aliases.join('، ') || '—' }}</td>
        </ng-container>

        <ng-container matColumnDef="type">
          <th mat-header-cell *matHeaderCellDef>النوع</th>
          <td mat-cell *matCellDef="let i">
            @if (i.selectable) {
              <span class="tag lime">اختيار</span>
            }
            @if (i.staple) {
              <span class="tag">أساسي</span>
            }
            @if (!i.selectable && !i.staple) {
              <span class="tag coral">في الوصفات بس</span>
            }
          </td>
        </ng-container>

        <ng-container matColumnDef="used">
          <th mat-header-cell *matHeaderCellDef>مستخدم في</th>
          <td mat-cell *matCellDef="let i" class="muted">{{ i.usedInDishes }} أكلة</td>
        </ng-container>

        <ng-container matColumnDef="sort">
          <th mat-header-cell *matHeaderCellDef>الترتيب</th>
          <td mat-cell *matCellDef="let i" class="muted">{{ i.sortOrder }}</td>
        </ng-container>

        <ng-container matColumnDef="actions">
          <th mat-header-cell *matHeaderCellDef></th>
          <td mat-cell *matCellDef="let i" class="actions">
            <button matIconButton (click)="view(i)" matTooltip="عرض" [attr.aria-label]="'عرض ' + i.name">
              <mat-icon>visibility</mat-icon>
            </button>
            <button matIconButton (click)="edit(i)" matTooltip="تعديل" aria-label="تعديل">
              <mat-icon>edit</mat-icon>
            </button>
            <button
              matIconButton
              (click)="remove(i)"
              [matTooltip]="i.usedInDishes ? 'مستخدم في وصفات، شيله منها الأول' : 'مسح'"
              aria-label="مسح"
            >
              <mat-icon>delete_outline</mat-icon>
            </button>
          </td>
        </ng-container>

        <tr mat-header-row *matHeaderRowDef="columns"></tr>
        <tr mat-row *matRowDef="let row; columns: columns"></tr>
        <tr class="mat-row" *matNoDataRow>
          <td class="mat-cell empty" [attr.colspan]="columns.length">
            {{ loading() ? 'بنحمّل…' : 'مفيش نتايج' }}
          </td>
        </tr>
      </table>
    </div>
  `,
  styles: `
    .search { width: 220px; }
    .emoji { display: inline-block; width: 36px; font-size: 18px; }
    .thumb { width: 28px; height: 28px; border-radius: 8px; object-fit: cover; vertical-align: middle; margin-inline-end: 8px; }
    .actions { white-space: nowrap; text-align: end; }
    .empty { padding: 32px; text-align: center; color: var(--mat-sys-on-surface-variant); }
  `,
})
export class IngredientListPage {
  private readonly api = inject(AdminApi);
  private readonly dialog = inject(MatDialog);
  private readonly snack = inject(MatSnackBar);

  protected readonly columns = ['name', 'category', 'aliases', 'type', 'used', 'sort', 'actions'];
  protected readonly categoryLabel: Record<string, string> = CATEGORY_LABEL;
  protected readonly items = signal<AdminIngredient[]>([]);
  protected readonly loading = signal(true);
  protected readonly query = signal('');

  protected readonly chipsCount = computed(() => this.items().filter((i) => i.selectable).length);
  protected readonly staplesCount = computed(() => this.items().filter((i) => i.staple).length);
  protected readonly filtered = computed(() => {
    const q = this.query();
    return this.items().filter((i) =>
      matchesQuery(q, i.name, ...i.aliases, i.category ? CATEGORY_LABEL[i.category] : ''),
    );
  });

  constructor() {
    this.load();
  }

  private load(): void {
    this.loading.set(true);
    this.api.ingredients().subscribe({
      next: (list) => {
        this.items.set(list);
        this.loading.set(false);
      },
      error: (e: unknown) => {
        this.loading.set(false);
        this.snack.open(errorMessage(e), 'تمام', { duration: 5000 });
      },
    });
  }

  view(ingredient: AdminIngredient): void {
    this.dialog
      .open<IngredientViewDialog, AdminIngredient, 'edit'>(IngredientViewDialog, { data: ingredient, width: '520px' })
      .afterClosed()
      .subscribe((next) => {
        if (next === 'edit') this.edit(ingredient);
      });
  }

  edit(ingredient: AdminIngredient | null): void {
    const maxSort = Math.max(0, ...this.items().filter((i) => !i.staple).map((i) => i.sortOrder));
    const data: IngredientDialogData = { ingredient, nextSortOrder: maxSort + 1 };
    this.dialog
      .open(IngredientDialog, { data, width: '520px' })
      .afterClosed()
      .subscribe((saved?: AdminIngredient) => {
        if (!saved) return;
        this.snack.open(`اتحفظ "${saved.name}"`, undefined, { duration: 2500 });
        this.load();
      });
  }

  remove(ingredient: AdminIngredient): void {
    const data: ConfirmData = {
      title: `مسح "${ingredient.name}"؟`,
      message: 'المكون هيختفي من الاختيارات ومن المساعد الصوتي.',
      confirm: 'مسح',
      danger: true,
    };
    this.dialog
      .open(ConfirmDialog, { data, width: '420px' })
      .afterClosed()
      .subscribe((ok?: boolean) => {
        if (!ok) return;
        this.api.deleteIngredient(ingredient.id).subscribe({
          next: () => {
            this.items.update((list) => list.filter((i) => i.id !== ingredient.id));
            this.snack.open('اتمسح', undefined, { duration: 2500 });
          },
          error: (e: unknown) => this.snack.open(errorMessage(e), 'تمام', { duration: 7000 }),
        });
      });
  }
}
