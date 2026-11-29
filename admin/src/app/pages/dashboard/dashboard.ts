import { Component, inject, signal } from '@angular/core';
import { MatButtonModule } from '@angular/material/button';
import { MatIconModule } from '@angular/material/icon';
import { MatProgressBarModule } from '@angular/material/progress-bar';
import { RouterLink } from '@angular/router';

import { AdminApi } from '../../core/admin-api.service';
import { errorMessage } from '../../core/errors';
import { MEALS, Stats } from '../../core/models';

@Component({
  selector: 'app-dashboard',
  imports: [RouterLink, MatButtonModule, MatIconModule, MatProgressBarModule],
  template: `
    <div class="page-header">
      <div>
        <h1>أهلاً 👋</h1>
        <div class="sub">اللي بتعدّله هنا بيظهر في الموبايل أول ما المستخدم يفتح التطبيق.</div>
      </div>
      <span class="grow"></span>
      <a matButton="filled" routerLink="/dishes/new"><mat-icon>add</mat-icon> أكلة جديدة</a>
    </div>

    @if (loading()) {
      <mat-progress-bar mode="indeterminate" />
    }
    @if (error()) {
      <div class="panel error">{{ error() }}</div>
    }

    @if (stats(); as s) {
      <div class="grid">
        <a class="stat lime" routerLink="/dishes">
          <mat-icon>restaurant_menu</mat-icon>
          <div class="num">{{ s.activeDishes }}</div>
          <div class="label">أكلة ظاهرة في التطبيق</div>
          <div class="hint">من {{ s.dishes }} أكلة</div>
        </a>
        <a class="stat" routerLink="/ingredients">
          <mat-icon>egg_alt</mat-icon>
          <div class="num">{{ s.ingredients }}</div>
          <div class="label">مكون</div>
          <div class="hint">اختيارات + أساسيات</div>
        </a>
        @for (meal of meals; track meal.value) {
          <div class="stat">
            <mat-icon>{{ meal.icon }}</mat-icon>
            <div class="num">{{ s.activeDishesPerMeal[meal.value] ?? 0 }}</div>
            <div class="label">أكلة {{ meal.label }}</div>
            @if ((s.activeDishesPerMeal[meal.value] ?? 0) < 3) {
              <div class="hint warn">قليل، ضيف أكلات أكتر</div>
            }
          </div>
        }
      </div>
    }
  `,
  styles: `
    .grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(210px, 1fr)); gap: 16px; }
    .stat {
      display: block; text-decoration: none; color: inherit; padding: 20px; border-radius: 24px;
      background: var(--mat-sys-surface-container-low); border: 1px solid var(--mat-sys-outline-variant);
    }
    .stat.lime { background: var(--brand-lime); color: var(--brand-ink); border-color: transparent; }
    .stat mat-icon { opacity: .8; }
    .num { font-size: 40px; font-weight: 700; line-height: 1.2; margin-top: 8px; }
    .label { font-size: 15px; font-weight: 500; }
    .hint { font-size: 13px; opacity: .7; margin-top: 4px; }
    .hint.warn { color: var(--brand-coral); opacity: 1; }
    .error { color: var(--mat-sys-error); margin-bottom: 16px; }
  `,
})
export class DashboardPage {
  private readonly api = inject(AdminApi);

  protected readonly meals = MEALS;
  protected readonly stats = signal<Stats | null>(null);
  protected readonly loading = signal(true);
  protected readonly error = signal<string | null>(null);

  constructor() {
    this.api.stats().subscribe({
      next: (s) => {
        this.stats.set(s);
        this.loading.set(false);
      },
      error: (e: unknown) => {
        this.error.set(errorMessage(e));
        this.loading.set(false);
      },
    });
  }
}
