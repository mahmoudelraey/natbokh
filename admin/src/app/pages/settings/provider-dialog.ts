import { Component, inject, signal } from '@angular/core';
import { FormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { MatButtonModule } from '@angular/material/button';
import { MAT_DIALOG_DATA, MatDialogModule, MatDialogRef } from '@angular/material/dialog';
import { MatFormFieldModule } from '@angular/material/form-field';
import { MatIconModule } from '@angular/material/icon';
import { MatInputModule } from '@angular/material/input';
import { MatSelectModule } from '@angular/material/select';
import { MatSlideToggleModule } from '@angular/material/slide-toggle';

import { AdminApi } from '../../core/admin-api.service';
import { errorMessage } from '../../core/errors';
import { AiProviderRequest, AiProviderView, SettingsView } from '../../core/models';

export interface ProviderDialogData {
  provider: AiProviderView | null;
}

/** Add or edit one AI service. The saved API key is never shown, only its last characters. */
@Component({
  selector: 'app-provider-dialog',
  imports: [
    ReactiveFormsModule,
    MatDialogModule,
    MatFormFieldModule,
    MatInputModule,
    MatSelectModule,
    MatSlideToggleModule,
    MatButtonModule,
    MatIconModule,
  ],
  template: `
    <h2 mat-dialog-title>{{ p ? 'تعديل ' + p.label : 'خدمة ذكاء اصطناعي جديدة' }}</h2>
    <form [formGroup]="form" (ngSubmit)="save()">
      <mat-dialog-content class="content">
        <div class="row">
          <mat-form-field appearance="outline" class="grow">
            <mat-label>الاسم</mat-label>
            <input matInput formControlName="label" placeholder="OpenRouter" />
          </mat-form-field>
          <mat-form-field appearance="outline" class="grow">
            <mat-label>الـ id</mat-label>
            <input matInput formControlName="id" placeholder="openrouter" dir="ltr" />
            <mat-hint>إنجليزي صغير وأرقام و - · مش بيتغيّر بعد الحفظ</mat-hint>
          </mat-form-field>
        </div>

        <div class="row">
          <mat-form-field appearance="outline" class="type">
            <mat-label>النوع</mat-label>
            <mat-select formControlName="type">
              <mat-option value="openai">OpenAI-compatible</mat-option>
              <mat-option value="ollama">Ollama</mat-option>
            </mat-select>
          </mat-form-field>
          <mat-form-field appearance="outline" class="grow">
            <mat-label>الموديل</mat-label>
            <input matInput formControlName="model" dir="ltr" placeholder="openai/gpt-oss-120b" />
          </mat-form-field>
        </div>

        <mat-form-field appearance="outline">
          <mat-label>رابط الـ API</mat-label>
          <input matInput formControlName="baseUrl" dir="ltr" placeholder="https://api.groq.com/openai/v1" />
        </mat-form-field>

        <mat-form-field appearance="outline">
          <mat-label>API key</mat-label>
          <input
            matInput
            formControlName="apiKey"
            type="password"
            autocomplete="new-password"
            dir="ltr"
            [placeholder]="p?.apiKeySet ? 'محفوظ ' + (p.apiKeyHint ?? '') + ' · اكتب جديد لو عايز تغيّره' : 'فاضي'"
          />
          @if (p?.apiKeyUnreadable) {
            <mat-hint class="warn">المفتاح المحفوظ مش مقروء (SETTINGS_SECRET اتغيّر): اكتبه تاني</mat-hint>
          } @else if (p?.apiKeySet) {
            <mat-hint>سيبه فاضي عشان يفضل المفتاح المحفوظ</mat-hint>
          }
        </mat-form-field>
        @if (p?.apiKeySet) {
          <mat-slide-toggle formControlName="clearApiKey">امسح المفتاح المحفوظ</mat-slide-toggle>
        }

        <div class="row">
          <mat-form-field appearance="outline" class="grow">
            <mat-label>الحد اليومي</mat-label>
            <input matInput type="number" min="0" formControlName="dailyLimit" />
            <mat-hint>صفر = من غير حد</mat-hint>
          </mat-form-field>
          <mat-form-field appearance="outline" class="grow">
            <mat-label>طلبات في نفس الوقت</mat-label>
            <input matInput type="number" min="1" max="20" formControlName="maxConcurrent" />
          </mat-form-field>
        </div>
        <div class="row">
          <mat-form-field appearance="outline" class="grow">
            <mat-label>المهلة (ثواني)</mat-label>
            <input matInput type="number" min="5" max="600" formControlName="timeoutSeconds" />
          </mat-form-field>
          <mat-form-field appearance="outline" class="grow">
            <mat-label>أقصى طول (tokens)</mat-label>
            <input matInput type="number" min="0" formControlName="maxTokens" />
            <mat-hint>فاضي أو صفر = القيمة العامة</mat-hint>
          </mat-form-field>
        </div>

        <mat-form-field appearance="outline">
          <mat-label>إعدادات إضافية (سطر لكل واحدة: key=value)</mat-label>
          <textarea matInput rows="2" formControlName="extraBody" dir="ltr" placeholder="reasoning_effort=low"></textarea>
        </mat-form-field>

        <mat-slide-toggle formControlName="enabled">شغّالة</mat-slide-toggle>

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
    .content { display: grid; gap: 4px; min-width: min(560px, 82vw); }
    .row { display: flex; gap: 10px; flex-wrap: wrap; }
    .grow { flex: 1; min-width: 180px; }
    .type { width: 200px; }
    .warn { color: var(--mat-sys-error); }
    .error {
      color: var(--mat-sys-error); background: var(--mat-sys-error-container);
      padding: 10px 14px; border-radius: 12px; font-size: 14px; margin-top: 8px;
    }
  `,
})
export class ProviderDialog {
  private readonly data = inject<ProviderDialogData>(MAT_DIALOG_DATA);
  private readonly ref = inject(MatDialogRef<ProviderDialog, SettingsView>);
  private readonly api = inject(AdminApi);

  protected readonly p = this.data.provider;
  protected readonly saving = signal(false);
  protected readonly error = signal<string | null>(null);

  protected readonly form = inject(FormBuilder).nonNullable.group({
    id: [{ value: this.p?.id ?? '', disabled: !!this.p }, [Validators.required, Validators.pattern(/^[a-z0-9][a-z0-9-]{1,39}$/)]],
    label: [this.p?.label ?? '', [Validators.required, Validators.maxLength(80)]],
    type: [this.p?.type ?? 'openai'],
    model: [this.p?.model ?? '', Validators.required],
    baseUrl: [this.p?.baseUrl ?? '', [Validators.required, Validators.pattern(/^https?:\/\/\S+$/)]],
    apiKey: [''],
    clearApiKey: [false],
    dailyLimit: [this.p?.dailyLimit ?? 0],
    maxConcurrent: [this.p?.maxConcurrent ?? 4],
    timeoutSeconds: [this.p?.timeoutSeconds ?? 60],
    maxTokens: [this.p?.maxTokens ?? (null as number | null)],
    extraBody: [
      Object.entries(this.p?.extraBody ?? {})
        .map(([k, v]) => `${k}=${v}`)
        .join('\n'),
    ],
    enabled: [this.p?.enabled ?? true],
  });

  save(): void {
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      this.error.set('كمّل الحقول المطلوبة (الاسم، الـ id، الموديل، والرابط بـ http أو https)');
      return;
    }
    const v = this.form.getRawValue();
    const extraBody: Record<string, string> = {};
    for (const line of v.extraBody.split('\n')) {
      const at = line.indexOf('=');
      if (at > 0) {
        extraBody[line.slice(0, at).trim()] = line.slice(at + 1).trim();
      }
    }
    const body: AiProviderRequest = {
      id: v.id.trim(),
      label: v.label.trim(),
      type: v.type,
      enabled: v.enabled,
      baseUrl: v.baseUrl.trim(),
      apiKey: v.apiKey.trim() || undefined,
      clearApiKey: v.clearApiKey,
      model: v.model.trim(),
      timeoutSeconds: Number(v.timeoutSeconds) || 60,
      dailyLimit: Number(v.dailyLimit) || 0,
      maxConcurrent: Number(v.maxConcurrent) || 1,
      maxTokens: v.maxTokens ? Number(v.maxTokens) : null,
      extraBody,
    };
    this.saving.set(true);
    this.error.set(null);
    const request = this.p ? this.api.updateProvider(this.p.id, body) : this.api.addProvider(body);
    request.subscribe({
      next: (view) => this.ref.close(view),
      error: (e: unknown) => {
        this.saving.set(false);
        this.error.set(errorMessage(e));
      },
    });
  }
}
