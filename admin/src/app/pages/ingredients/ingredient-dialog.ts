import { Component, inject, signal } from '@angular/core';
import { FormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { MatButtonModule } from '@angular/material/button';
import { MAT_DIALOG_DATA, MatDialogModule, MatDialogRef } from '@angular/material/dialog';
import { MatFormFieldModule } from '@angular/material/form-field';
import { MatInputModule } from '@angular/material/input';
import { MatSelectModule } from '@angular/material/select';
import { MatSlideToggleModule } from '@angular/material/slide-toggle';

import { AdminApi } from '../../core/admin-api.service';
import { errorMessage } from '../../core/errors';
import { ImagePicker } from '../../shared/image-picker';
import {
  AdminIngredient,
  CATEGORY_LABEL,
  IngredientCategory,
  IngredientRequest,
} from '../../core/models';

export interface IngredientDialogData {
  ingredient: AdminIngredient | null;
  nextSortOrder: number;
}

@Component({
  selector: 'app-ingredient-dialog',
  imports: [
    ReactiveFormsModule,
    MatDialogModule,
    MatFormFieldModule,
    MatInputModule,
    MatSelectModule,
    MatSlideToggleModule,
    MatButtonModule,
    ImagePicker,
  ],
  template: `
    <h2 mat-dialog-title>{{ data.ingredient ? 'تعديل مكون' : 'مكون جديد' }}</h2>
    <form [formGroup]="form" (ngSubmit)="save()">
      <mat-dialog-content class="content">
        <div class="row">
          <mat-form-field appearance="outline" class="emoji">
            <mat-label>إيموجي</mat-label>
            <input matInput formControlName="emoji" maxlength="16" placeholder="🍗" />
          </mat-form-field>
          <mat-form-field appearance="outline" class="name">
            <mat-label>الاسم</mat-label>
            <input matInput formControlName="name" placeholder="فراخ" />
            @if (form.controls.name.hasError('required')) {
              <mat-error>الاسم مطلوب</mat-error>
            }
          </mat-form-field>
        </div>

        <app-image-picker
          formControlName="image"
          kind="ingredient"
          label="صورة المكون"
          hint="صورة حقيقية للمكون (يفضّل مربعة). لو مفيش، التطبيق بيعرض الإيموجي."
        />

        <mat-form-field appearance="outline" class="full">
          <mat-label>القسم</mat-label>
          <mat-select formControlName="category">
            <mat-option value="">من غير قسم (أساسيات زي الزيت والملح)</mat-option>
            @for (c of categories; track c.value) {
              <mat-option [value]="c.value">{{ c.label }}</mat-option>
            }
          </mat-select>
          <mat-hint>المجموعة اللي يظهر فيها في "أقسام المكونات" في التطبيق</mat-hint>
        </mat-form-field>

        <mat-form-field appearance="outline" class="full">
          <mat-label>أسماء تانية (افصل بفاصلة)</mat-label>
          <input matInput formControlName="aliases" placeholder="دجاج، فرخة" />
          <mat-hint>عشان المساعد الصوتي يفهم لو المستخدم قال اسم تاني</mat-hint>
        </mat-form-field>

        <mat-form-field appearance="outline" class="full">
          <mat-label>الترتيب</mat-label>
          <input matInput type="number" min="0" formControlName="sortOrder" />
          <mat-hint>الأصغر بيظهر الأول في الاختيارات</mat-hint>
        </mat-form-field>

        <div class="toggles">
          <mat-slide-toggle formControlName="selectable">يظهر كاختيار في الرئيسية</mat-slide-toggle>
          <mat-slide-toggle formControlName="staple">
            أساسي (زيت، ملح، مية…) — عمره ما يتحسب ناقص
          </mat-slide-toggle>
        </div>

        @if (error()) {
          <div class="error" role="alert">{{ error() }}</div>
        }
      </mat-dialog-content>
      <mat-dialog-actions align="end">
        <button matButton type="button" mat-dialog-close>إلغاء</button>
        <button matButton="filled" type="submit" [disabled]="saving()">حفظ</button>
      </mat-dialog-actions>
    </form>
  `,
  styles: `
    .content { display: grid; gap: 4px; min-width: min(440px, 80vw); }
    .row { display: flex; gap: 10px; }
    .emoji { width: 110px; }
    .name { flex: 1; }
    .toggles { display: grid; gap: 14px; margin: 12px 0 4px; }
    .error {
      color: var(--mat-sys-error); background: var(--mat-sys-error-container);
      padding: 10px 14px; border-radius: 12px; font-size: 14px; margin-top: 8px;
    }
  `,
})
export class IngredientDialog {
  protected readonly data = inject<IngredientDialogData>(MAT_DIALOG_DATA);
  private readonly ref = inject(MatDialogRef<IngredientDialog, AdminIngredient>);
  private readonly api = inject(AdminApi);

  protected readonly categories = (Object.keys(CATEGORY_LABEL) as IngredientCategory[]).map((value) => ({
    value,
    label: CATEGORY_LABEL[value],
  }));

  protected readonly saving = signal(false);
  protected readonly error = signal<string | null>(null);

  protected readonly form = inject(FormBuilder).nonNullable.group({
    name: [this.data.ingredient?.name ?? '', [Validators.required, Validators.maxLength(60)]],
    emoji: [this.data.ingredient?.emoji ?? ''],
    aliases: [(this.data.ingredient?.aliases ?? []).join('، ')],
    sortOrder: [this.data.ingredient?.sortOrder ?? this.data.nextSortOrder, [Validators.min(0)]],
    selectable: [this.data.ingredient?.selectable ?? true],
    staple: [this.data.ingredient?.staple ?? false],
    category: [(this.data.ingredient?.category ?? '') as IngredientCategory | ''],
    image: [this.data.ingredient?.image ?? ''],
  });

  save(): void {
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      return;
    }
    const v = this.form.getRawValue();
    const body: IngredientRequest = {
      name: v.name.trim(),
      emoji: v.emoji.trim(),
      sortOrder: Number(v.sortOrder) || 0,
      selectable: v.selectable,
      staple: v.staple,
      category: v.category,
      image: v.image,
      aliases: v.aliases
        .split(/[,،]/)
        .map((a) => a.trim())
        .filter((a) => a.length > 0),
    };
    this.saving.set(true);
    this.error.set(null);
    const existing = this.data.ingredient;
    const request = existing
      ? this.api.updateIngredient(existing.id, body)
      : this.api.createIngredient(body);
    request.subscribe({
      next: (saved) => this.ref.close(saved),
      error: (e: unknown) => {
        this.saving.set(false);
        this.error.set(errorMessage(e));
      },
    });
  }
}
