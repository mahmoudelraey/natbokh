import { Component, inject, signal } from '@angular/core';
import { FormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { MatButtonModule } from '@angular/material/button';
import { MatFormFieldModule } from '@angular/material/form-field';
import { MatIconModule } from '@angular/material/icon';
import { MatInputModule } from '@angular/material/input';
import { MatProgressBarModule } from '@angular/material/progress-bar';
import { Router } from '@angular/router';
import { HttpErrorResponse } from '@angular/common/http';

import { AuthService } from '../../core/auth.service';
import { errorMessage } from '../../core/errors';
import { ThemeService } from '../../core/theme.service';

@Component({
  selector: 'app-login',
  imports: [
    ReactiveFormsModule,
    MatFormFieldModule,
    MatInputModule,
    MatButtonModule,
    MatIconModule,
    MatProgressBarModule,
  ],
  template: `
    <div class="wrap">
      <button class="theme" matIconButton (click)="theme.toggle()" aria-label="تغيير الوضع">
        <mat-icon>{{ theme.mode() === 'dark' ? 'light_mode' : 'dark_mode' }}</mat-icon>
      </button>

      <form class="card" [formGroup]="form" (ngSubmit)="submit()">
        @if (loading()) {
          <mat-progress-bar mode="indeterminate" class="bar" />
        }
        <div class="logo">✦</div>
        <h1>لوحة التحكم</h1>
        <p class="muted">نطبخ إيه النهارده؟ · إدارة الأكلات والمكونات</p>

        <mat-form-field appearance="outline" class="full">
          <mat-label>اسم المستخدم</mat-label>
          <input matInput formControlName="username" autocomplete="username" dir="ltr" />
        </mat-form-field>

        <mat-form-field appearance="outline" class="full">
          <mat-label>كلمة المرور</mat-label>
          <input
            matInput
            [type]="showPassword() ? 'text' : 'password'"
            formControlName="password"
            autocomplete="current-password"
            dir="ltr"
          />
          <button
            matIconButton
            matSuffix
            type="button"
            (click)="showPassword.set(!showPassword())"
            [attr.aria-label]="showPassword() ? 'إخفاء كلمة المرور' : 'إظهار كلمة المرور'"
          >
            <mat-icon>{{ showPassword() ? 'visibility_off' : 'visibility' }}</mat-icon>
          </button>
        </mat-form-field>

        @if (error()) {
          <div class="error" role="alert">{{ error() }}</div>
        }

        <button matButton="filled" class="submit" type="submit" [disabled]="loading()">
          دخول
        </button>
      </form>
    </div>
  `,
  styles: `
    .wrap {
      min-height: 100vh; display: grid; place-items: center; padding: 24px;
      background:
        radial-gradient(600px 400px at 85% 0%, color-mix(in srgb, var(--brand-lime) 18%, transparent), transparent),
        var(--mat-sys-surface);
    }
    .theme { position: fixed; top: 16px; inset-inline-end: 16px; }
    .card {
      position: relative; overflow: hidden; width: min(400px, 100%);
      padding: 32px 28px 28px; border-radius: 28px;
      background: var(--mat-sys-surface-container-low);
      border: 1px solid var(--mat-sys-outline-variant);
    }
    .bar { position: absolute; top: 0; inset-inline: 0; }
    .logo {
      width: 56px; height: 56px; border-radius: 16px; display: grid; place-items: center;
      background: var(--brand-lime); color: var(--brand-ink); font-size: 26px;
    }
    h1 { margin: 16px 0 4px; font-size: 26px; }
    p { margin: 0 0 24px; }
    .error {
      color: var(--mat-sys-error); background: var(--mat-sys-error-container);
      padding: 10px 14px; border-radius: 12px; margin-bottom: 16px; font-size: 14px;
    }
    .submit { width: 100%; height: 52px; font-size: 16px; }
  `,
})
export class LoginPage {
  private readonly fb = inject(FormBuilder);
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);
  protected readonly theme = inject(ThemeService);

  protected readonly form = this.fb.nonNullable.group({
    username: ['', Validators.required],
    password: ['', Validators.required],
  });
  protected readonly loading = signal(false);
  protected readonly error = signal<string | null>(null);
  protected readonly showPassword = signal(false);

  submit(): void {
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      return;
    }
    const { username, password } = this.form.getRawValue();
    this.loading.set(true);
    this.error.set(null);
    this.auth.login(username.trim(), password).subscribe({
      next: () => void this.router.navigate(['/dashboard']),
      error: (err: unknown) => {
        this.loading.set(false);
        this.error.set(
          err instanceof HttpErrorResponse && err.status === 401
            ? 'اسم المستخدم أو كلمة المرور غلط'
            : errorMessage(err),
        );
      },
    });
  }
}
