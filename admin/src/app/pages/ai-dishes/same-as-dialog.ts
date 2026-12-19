import { Component, computed, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { MatButtonModule } from '@angular/material/button';
import { MAT_DIALOG_DATA, MatDialogModule, MatDialogRef } from '@angular/material/dialog';
import { MatFormFieldModule } from '@angular/material/form-field';
import { MatIconModule } from '@angular/material/icon';
import { MatInputModule } from '@angular/material/input';
import { MatProgressBarModule } from '@angular/material/progress-bar';
import { MatRadioModule } from '@angular/material/radio';

import { AdminApi } from '../../core/admin-api.service';
import { AdminAiDish, Dish } from '../../core/models';
import { matchesQuery } from '../../shared/search';

/**
 * "دي نفس أكلة…": pick which of our dishes this AI dish really is. The likely ones come
 * first; search to find any other. Closes with the chosen dish's id.
 */
@Component({
  selector: 'app-same-as-dialog',
  imports: [
    FormsModule,
    MatDialogModule,
    MatButtonModule,
    MatFormFieldModule,
    MatInputModule,
    MatIconModule,
    MatRadioModule,
    MatProgressBarModule,
  ],
  template: `
    <h2 mat-dialog-title>دي نفس أكلة…</h2>
    <mat-dialog-content>
      <p class="hint">
        «{{ data.dish.dish.name }}» هتبقى اسم تاني للأكلة اللي هتختارها، والتطبيق هيعرض وصفتنا بدالها من دلوقتي.
        نسخة الذكاء الاصطناعي هتستخبى (مش هتتمسح).
      </p>
      <mat-form-field appearance="outline" subscriptSizing="dynamic" class="search">
        <mat-icon matPrefix>search</mat-icon>
        <input matInput placeholder="دوّر في الأكلات" [ngModel]="query()" (ngModelChange)="query.set($event)" />
      </mat-form-field>
      @if (loading()) {
        <mat-progress-bar mode="indeterminate" />
      }
      @if (!loading() && shown().length === 0) {
        <p class="hint">مفيش أكلة بالاسم ده</p>
      }
      <mat-radio-group class="list" [ngModel]="chosen()" (ngModelChange)="chosen.set($event)">
        @for (d of shown(); track d.id) {
          <mat-radio-button [value]="d.id">
            <strong>{{ d.name }}</strong>
            @if (d.aliases?.length) {
              <span class="muted"> · {{ d.aliases!.join('، ') }}</span>
            }
            @if (!query() && suggested().includes(d.id) && $first) {
              <span class="tag">الأقرب</span>
            }
          </mat-radio-button>
        }
      </mat-radio-group>
    </mat-dialog-content>
    <mat-dialog-actions align="end">
      <button matButton mat-dialog-close>إلغاء</button>
      <button matButton="filled" [disabled]="!chosen()" (click)="ref.close(chosen())">نفس الأكلة</button>
    </mat-dialog-actions>
  `,
  styles: `
    .hint { color: var(--mat-sys-on-surface-variant); margin: 0 0 12px; line-height: 1.6; }
    .search { width: 100%; margin-bottom: 8px; }
    .list { display: flex; flex-direction: column; gap: 2px; max-height: 340px; overflow: auto; }
    .muted { color: var(--mat-sys-on-surface-variant); font-size: 13px; }
    .tag { margin-inline-start: 8px; padding: 1px 8px; border-radius: 10px; font-size: 12px;
      background: var(--brand-lime); color: #0c0c0e; }
  `,
})
export class SameAsDialog {
  protected readonly data = inject<{ dish: AdminAiDish }>(MAT_DIALOG_DATA);
  protected readonly ref = inject(MatDialogRef<SameAsDialog, string>);
  private readonly api = inject(AdminApi);

  protected readonly query = signal('');
  protected readonly chosen = signal<string | null>(null);
  protected readonly loading = signal(true);
  private readonly similar = signal<Dish[]>([]);
  private readonly all = signal<Dish[]>([]);
  protected readonly suggested = computed(() => this.similar().map((d) => d.id));

  /** No search: the likely ones. Searching: every dish whose name or other names match. */
  protected readonly shown = computed(() => {
    const q = this.query().trim();
    if (!q) return this.similar();
    return this.all()
      .filter((d) => matchesQuery(q, d.name, ...(d.aliases ?? [])))
      .slice(0, 30);
  });

  constructor() {
    let pending = 2;
    const done = () => {
      if (--pending === 0) this.loading.set(false);
    };
    this.api.similarAiDish(this.data.dish.id).subscribe({
      next: (list) => {
        this.similar.set(list);
        if (list.length) this.chosen.set(list[0].id);
        done();
      },
      error: done,
    });
    this.api.dishes().subscribe({ next: (list) => (this.all.set(list), done()), error: done });
  }
}
