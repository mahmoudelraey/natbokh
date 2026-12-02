import { Component, OnInit, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { MatButtonModule } from '@angular/material/button';
import { MatDialog } from '@angular/material/dialog';
import { MatFormFieldModule } from '@angular/material/form-field';
import { MatIconModule } from '@angular/material/icon';
import { MatInputModule } from '@angular/material/input';
import { MatProgressBarModule } from '@angular/material/progress-bar';
import { MatSelectModule } from '@angular/material/select';
import { MatSlideToggleModule } from '@angular/material/slide-toggle';
import { MatSnackBar } from '@angular/material/snack-bar';
import { MatTooltipModule } from '@angular/material/tooltip';
import { Router } from '@angular/router';

import { AdminApi } from '../../core/admin-api.service';
import { AuthService } from '../../core/auth.service';
import { errorMessage } from '../../core/errors';
import { AiProviderRequest, AiProviderView, SettingGroup, SettingView, SettingsView } from '../../core/models';
import { ConfirmData, ConfirmDialog } from '../../shared/confirm-dialog';
import { ProviderDialog, ProviderDialogData } from './provider-dialog';

/**
 * Every app setting, saved in the database. Changes apply on the server at once
 * (no restart, no redeploy). API keys are stored encrypted and never shown again.
 */
@Component({
  selector: 'app-settings',
  imports: [
    FormsModule,
    MatButtonModule,
    MatFormFieldModule,
    MatIconModule,
    MatInputModule,
    MatProgressBarModule,
    MatSelectModule,
    MatSlideToggleModule,
    MatTooltipModule,
  ],
  template: `
    <div class="page-header">
      <div>
        <h1>الإعدادات</h1>
        <div class="sub">محفوظة في قاعدة البيانات · أي تغيير بيتطبّق على السيرفر على طول من غير إعادة تشغيل</div>
      </div>
    </div>

    @if (loading()) {
      <mat-progress-bar mode="indeterminate" />
    }

    @if (view(); as v) {
      @if (!v.secretConfigured) {
        <div class="banner" role="alert">
          <mat-icon>warning</mat-icon>
          <span>
            SETTINGS_SECRET مش متظبط على السيرفر، فالمفاتيح محمية بمفتاح تجريبي. حطّه في deploy/.env قبل ما
            تكتب مفاتيح حقيقية.
          </span>
        </div>
      }

      <section class="panel">
        <div class="panel-head">
          <h2 class="panel-title">خدمات الذكاء الاصطناعي</h2>
          <span class="grow"></span>
          <button matButton="tonal" (click)="editProvider(null)">
            <mat-icon>add</mat-icon>
            خدمة جديدة
          </button>
        </div>
        <p class="muted small">كل الخدمات الشغّالة بيتبعت لها الطلب في نفس الوقت، والتطبيق بيعرض أسرع إجابة الأول.</p>
        <div class="providers">
          @for (p of v.providers; track p.id) {
            <div class="provider" [class.off]="!p.enabled">
              <mat-slide-toggle
                [checked]="p.enabled"
                (change)="toggleProvider(p, $event.checked)"
                [attr.aria-label]="'تشغيل ' + p.label"
              />
              <div class="p-main">
                <div class="p-title">
                  <strong>{{ p.label }}</strong>
                  <span class="tag" dir="ltr">{{ p.model }}</span>
                </div>
                <div class="muted small" dir="ltr">{{ p.baseUrl }}</div>
                <div class="small">
                  @if (p.apiKeyUnreadable) {
                    <span class="bad">المفتاح مش مقروء · اكتبه تاني</span>
                  } @else if (p.apiKeySet) {
                    <span class="ok">مفتاح محفوظ <span dir="ltr">{{ p.apiKeyHint }}</span></span>
                  } @else if (p.type === 'openai') {
                    <span class="bad">من غير مفتاح</span>
                  }
                  · الحد اليومي {{ p.dailyLimit || 'مفتوح' }}
                </div>
              </div>
              <button matIconButton (click)="editProvider(p)" matTooltip="تعديل" [attr.aria-label]="'تعديل ' + p.label">
                <mat-icon>edit</mat-icon>
              </button>
              <button matIconButton (click)="deleteProvider(p)" matTooltip="مسح" [attr.aria-label]="'مسح ' + p.label">
                <mat-icon>delete</mat-icon>
              </button>
            </div>
          } @empty {
            <p class="muted">مفيش خدمات. الذكاء الاصطناعي واقف لحد ما تضيف واحدة.</p>
          }
        </div>
      </section>

      @for (g of v.groups; track g.id) {
        <section class="panel">
          <h2 class="panel-title">{{ g.label }}</h2>
          <div class="fields">
            @for (s of g.settings; track s.key) {
              @switch (s.type) {
                @case ('CHOICE') {
                  <mat-form-field appearance="outline">
                    <mat-label>{{ s.label }}</mat-label>
                    <mat-select [ngModel]="draft()[s.key]" (ngModelChange)="set(s.key, $event)">
                      @for (c of s.choices; track c) {
                        <mat-option [value]="c">{{ c }}</mat-option>
                      }
                    </mat-select>
                    @if (s.help) {
                      <mat-hint>{{ s.help }}</mat-hint>
                    }
                  </mat-form-field>
                }
                @case ('SECRET') {
                  <div class="secret">
                    <mat-form-field appearance="outline">
                      <mat-label>{{ s.label }}</mat-label>
                      <input
                        matInput
                        type="password"
                        autocomplete="new-password"
                        dir="ltr"
                        [placeholder]="s.secretSet ? 'محفوظ ' + (s.secretHint ?? '') : 'فاضي'"
                        [ngModel]="draft()[s.key]"
                        (ngModelChange)="set(s.key, $event)"
                      />
                      @if (s.unreadable) {
                        <mat-hint class="bad">المحفوظ مش مقروء (SETTINGS_SECRET اتغيّر): اكتبه تاني</mat-hint>
                      } @else {
                        <mat-hint>{{ s.secretSet ? 'سيبه فاضي عشان يفضل المحفوظ' : s.help }}</mat-hint>
                      }
                    </mat-form-field>
                    @if (s.secretSet) {
                      <button
                        matButton
                        type="button"
                        (click)="toggleClear(s.key)"
                        [class.danger-text]="clearing().has(s.key)"
                      >
                        {{ clearing().has(s.key) ? 'هيتمسح عند الحفظ' : 'امسحه' }}
                      </button>
                    }
                  </div>
                }
                @case ('PASSWORD') {
                  <mat-form-field appearance="outline">
                    <mat-label>{{ s.label }}</mat-label>
                    <input
                      matInput
                      type="password"
                      autocomplete="new-password"
                      placeholder="••••••••"
                      [ngModel]="draft()[s.key]"
                      (ngModelChange)="set(s.key, $event)"
                    />
                    @if (s.help) {
                      <mat-hint>{{ s.help }}</mat-hint>
                    }
                  </mat-form-field>
                }
                @default {
                  <mat-form-field appearance="outline">
                    <mat-label>{{ s.label }}</mat-label>
                    <input
                      matInput
                      [type]="s.type === 'INT' || s.type === 'DECIMAL' ? 'number' : 'text'"
                      [attr.min]="s.min"
                      [attr.max]="s.max"
                      [attr.step]="s.type === 'DECIMAL' ? 0.05 : 1"
                      [attr.dir]="s.type === 'INT' || s.type === 'DECIMAL' ? null : 'ltr'"
                      [ngModel]="draft()[s.key]"
                      (ngModelChange)="set(s.key, $event)"
                    />
                    @if (s.help) {
                      <mat-hint>{{ s.help }}</mat-hint>
                    }
                  </mat-form-field>
                }
              }
            }
          </div>
          <div class="actions">
            @if (changed(g).length) {
              <span class="muted small">{{ changed(g).length }} تغيير</span>
              <button matButton type="button" (click)="reset(g)">تراجع</button>
            }
            <button matButton="filled" type="button" [disabled]="!changed(g).length || saving()" (click)="save(g)">
              احفظ
            </button>
          </div>
        </section>
      }
    }
  `,
  styles: `
    :host { display: grid; gap: 16px; }
    .banner {
      display: flex; gap: 10px; align-items: center; padding: 12px 16px; border-radius: 16px;
      background: var(--mat-sys-error-container); color: var(--mat-sys-on-error-container);
    }
    .panel-head { display: flex; align-items: center; gap: 8px; }
    .panel-head .panel-title { margin: 0; }
    .grow { flex: 1; }
    .small { font-size: 13px; }
    .fields {
      display: grid; gap: 8px 16px;
      grid-template-columns: repeat(auto-fill, minmax(280px, 1fr));
    }
    .secret { display: flex; align-items: flex-start; gap: 6px; }
    .secret mat-form-field { flex: 1; }
    .secret button { margin-top: 10px; }
    .actions { display: flex; justify-content: flex-end; align-items: center; gap: 8px; margin-top: 12px; }
    .providers { display: grid; gap: 8px; }
    .provider {
      display: flex; align-items: center; gap: 12px; padding: 12px 14px; border-radius: 16px;
      background: var(--mat-sys-surface-container);
    }
    .provider.off { opacity: 0.6; }
    .p-main { flex: 1; min-width: 0; display: grid; gap: 2px; }
    .p-main > div { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
    .p-title { display: flex; align-items: center; gap: 8px; }
    .ok { color: var(--mat-sys-primary); }
    .bad { color: var(--mat-sys-error); }
    .danger-text { color: var(--mat-sys-error); }
  `,
})
export class SettingsPage implements OnInit {
  private readonly api = inject(AdminApi);
  private readonly dialog = inject(MatDialog);
  private readonly snack = inject(MatSnackBar);
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);

  protected readonly view = signal<SettingsView | null>(null);
  protected readonly loading = signal(true);
  protected readonly saving = signal(false);
  /** What the form shows: saved values, or empty for secrets and passwords. */
  protected readonly draft = signal<Record<string, string>>({});
  protected readonly clearing = signal<Set<string>>(new Set());

  ngOnInit(): void {
    this.api.settings().subscribe({
      next: (v) => this.show(v),
      error: (e: unknown) => {
        this.loading.set(false);
        this.snack.open(errorMessage(e), 'تمام', { duration: 6000 });
      },
    });
  }

  private show(v: SettingsView): void {
    this.view.set(v);
    this.loading.set(false);
    const d: Record<string, string> = {};
    for (const g of v.groups) {
      for (const s of g.settings) {
        d[s.key] = s.value ?? '';
      }
    }
    this.draft.set(d);
    this.clearing.set(new Set());
  }

  protected set(key: string, value: unknown): void {
    this.draft.update((d) => ({ ...d, [key]: value == null ? '' : String(value) }));
  }

  protected toggleClear(key: string): void {
    this.clearing.update((c) => {
      const next = new Set(c);
      if (next.has(key)) {
        next.delete(key);
      } else {
        next.add(key);
      }
      return next;
    });
  }

  /** Keys of this group the admin changed (a typed secret or password counts as a change). */
  protected changed(g: SettingGroup): SettingView[] {
    const d = this.draft();
    return g.settings.filter((s) =>
      s.type === 'SECRET' || s.type === 'PASSWORD'
        ? (d[s.key] ?? '').trim() !== '' || this.clearing().has(s.key)
        : (d[s.key] ?? '') !== (s.value ?? ''),
    );
  }

  protected reset(g: SettingGroup): void {
    this.draft.update((d) => {
      const next = { ...d };
      for (const s of g.settings) {
        next[s.key] = s.value ?? '';
      }
      return next;
    });
    this.clearing.update((c) => new Set([...c].filter((k) => !g.settings.some((s) => s.key === k))));
  }

  protected save(g: SettingGroup): void {
    const changes = this.changed(g);
    const values: Record<string, string> = {};
    const clearSecrets: string[] = [];
    for (const s of changes) {
      if (s.type === 'SECRET' && this.clearing().has(s.key) && !(this.draft()[s.key] ?? '').trim()) {
        clearSecrets.push(s.key);
      } else {
        values[s.key] = this.draft()[s.key] ?? '';
      }
    }
    const loginChanged = g.id === 'ADMIN';
    this.saving.set(true);
    this.api.updateSettings({ values, clearSecrets }).subscribe({
      next: (v) => {
        this.saving.set(false);
        if (loginChanged) {
          // The saved login in this browser is the old one.
          this.snack.open('اتحفظ. ادخل تاني بالبيانات الجديدة', undefined, { duration: 4000 });
          this.auth.logout();
          void this.router.navigate(['/login']);
          return;
        }
        this.keepOtherDrafts(v, g);
        this.snack.open('اتحفظ واتطبّق على السيرفر', undefined, { duration: 2500 });
      },
      error: (e: unknown) => {
        this.saving.set(false);
        this.snack.open(errorMessage(e), 'تمام', { duration: 6000 });
      },
    });
  }

  /** New saved values for the saved group; unsaved edits in other groups stay. */
  private keepOtherDrafts(v: SettingsView, saved: SettingGroup): void {
    const before = this.draft();
    const clearing = this.clearing();
    this.show(v);
    const keep = this.view()!.groups.filter((g) => g.id !== saved.id).flatMap((g) => g.settings);
    this.draft.update((d) => {
      const next = { ...d };
      for (const s of keep) {
        next[s.key] = before[s.key] ?? next[s.key];
      }
      return next;
    });
    this.clearing.set(new Set([...clearing].filter((k) => keep.some((s) => s.key === k))));
  }

  // ---- AI services ----

  protected editProvider(p: AiProviderView | null): void {
    this.dialog
      .open<ProviderDialog, ProviderDialogData, SettingsView>(ProviderDialog, { data: { provider: p } })
      .afterClosed()
      .subscribe((v) => {
        if (v) {
          this.applyProviders(v);
          this.snack.open('اتحفظ واتطبّق على السيرفر', undefined, { duration: 2500 });
        }
      });
  }

  protected toggleProvider(p: AiProviderView, enabled: boolean): void {
    const body: AiProviderRequest = {
      label: p.label,
      type: p.type,
      enabled,
      baseUrl: p.baseUrl,
      model: p.model,
      timeoutSeconds: p.timeoutSeconds,
      dailyLimit: p.dailyLimit,
      maxConcurrent: p.maxConcurrent,
      maxTokens: p.maxTokens,
      extraBody: p.extraBody,
      sortOrder: p.sortOrder,
    };
    this.api.updateProvider(p.id, body).subscribe({
      next: (v) => this.applyProviders(v),
      error: (e: unknown) => {
        this.applyProviders(this.view()!);
        this.snack.open(errorMessage(e), 'تمام', { duration: 6000 });
      },
    });
  }

  protected deleteProvider(p: AiProviderView): void {
    this.dialog
      .open<ConfirmDialog, ConfirmData, boolean>(ConfirmDialog, {
        data: {
          title: 'مسح ' + p.label + '؟',
          message: 'الخدمة دي ومفتاحها هيتمسحوا. تقدر تضيفها تاني بعدين.',
          confirm: 'امسح',
          danger: true,
        },
      })
      .afterClosed()
      .subscribe((ok) => {
        if (!ok) {
          return;
        }
        this.api.deleteProvider(p.id).subscribe({
          next: (v) => {
            this.applyProviders(v);
            this.snack.open('اتمسحت', undefined, { duration: 2500 });
          },
          error: (e: unknown) => this.snack.open(errorMessage(e), 'تمام', { duration: 6000 }),
        });
      });
  }

  /** Only the AI services list changed: keep any unsaved edits in the other sections. */
  private applyProviders(v: SettingsView): void {
    const current = this.view();
    this.view.set(current ? { ...current, providers: [...v.providers] } : v);
  }
}
