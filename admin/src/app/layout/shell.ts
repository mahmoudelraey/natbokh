import { BreakpointObserver } from '@angular/cdk/layout';
import { Component, computed, inject } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import { MatButtonModule } from '@angular/material/button';
import { MatIconModule } from '@angular/material/icon';
import { MatListModule } from '@angular/material/list';
import { MatSidenavModule } from '@angular/material/sidenav';
import { MatToolbarModule } from '@angular/material/toolbar';
import { MatTooltipModule } from '@angular/material/tooltip';
import { Router, RouterLink, RouterLinkActive, RouterOutlet } from '@angular/router';
import { map } from 'rxjs';

import { AuthService } from '../core/auth.service';
import { ThemeService } from '../core/theme.service';

@Component({
  selector: 'app-shell',
  imports: [
    RouterOutlet,
    RouterLink,
    RouterLinkActive,
    MatSidenavModule,
    MatToolbarModule,
    MatListModule,
    MatIconModule,
    MatButtonModule,
    MatTooltipModule,
  ],
  template: `
    <mat-sidenav-container class="container">
      <mat-sidenav
        #nav
        [mode]="isMobile() ? 'over' : 'side'"
        [opened]="!isMobile()"
        class="sidenav"
      >
        <div class="brand">
          <span class="spark">✦</span>
          <div>
            <div class="brand-title">نطبخ إيه؟</div>
            <div class="brand-sub">لوحة التحكم</div>
          </div>
        </div>
        <mat-nav-list>
          @for (item of nav_items; track item.link) {
            <a
              mat-list-item
              [routerLink]="item.link"
              routerLinkActive
              #rla="routerLinkActive"
              [activated]="rla.isActive"
              (click)="isMobile() && nav.close()"
            >
              <mat-icon matListItemIcon>{{ item.icon }}</mat-icon>
              <span matListItemTitle>{{ item.label }}</span>
            </a>
          }
        </mat-nav-list>
      </mat-sidenav>

      <mat-sidenav-content>
        <mat-toolbar class="toolbar">
          @if (isMobile()) {
            <button matIconButton (click)="nav.toggle()" aria-label="القائمة">
              <mat-icon>menu</mat-icon>
            </button>
          }
          <span class="spacer"></span>
          <button
            matIconButton
            (click)="theme.toggle()"
            [matTooltip]="theme.mode() === 'dark' ? 'الوضع الفاتح' : 'الوضع الداكن'"
            aria-label="تغيير الوضع"
          >
            <mat-icon>{{ theme.mode() === 'dark' ? 'light_mode' : 'dark_mode' }}</mat-icon>
          </button>
          <span class="user">{{ auth.username() }}</span>
          <button matIconButton (click)="logout()" matTooltip="تسجيل الخروج" aria-label="تسجيل الخروج">
            <mat-icon>logout</mat-icon>
          </button>
        </mat-toolbar>
        <main class="content">
          <router-outlet />
        </main>
      </mat-sidenav-content>
    </mat-sidenav-container>
  `,
  styles: `
    .container { height: 100vh; }
    .sidenav { width: 248px; border-inline-end: 1px solid var(--mat-sys-outline-variant); }
    .brand { display: flex; align-items: center; gap: 12px; padding: 22px 20px 14px; }
    .spark {
      width: 40px; height: 40px; border-radius: 12px; display: grid; place-items: center;
      background: var(--brand-lime); color: #0c0c0e; font-size: 20px;
    }
    .brand-title { font-weight: 700; font-size: 18px; }
    .brand-sub { font-size: 13px; color: var(--mat-sys-on-surface-variant); }
    .toolbar {
      position: sticky; top: 0; z-index: 2; gap: 4px;
      background: var(--mat-sys-surface); border-bottom: 1px solid var(--mat-sys-outline-variant);
    }
    .spacer { flex: 1; }
    .user { font-size: 14px; color: var(--mat-sys-on-surface-variant); margin-inline: 8px; }
    .content { padding: 24px; max-width: 1280px; margin: 0 auto; }
    @media (max-width: 600px) { .content { padding: 16px; } }
  `,
})
export class Shell {
  protected readonly auth = inject(AuthService);
  protected readonly theme = inject(ThemeService);
  private readonly router = inject(Router);

  protected readonly isMobile = toSignal(
    inject(BreakpointObserver)
      .observe('(max-width: 900px)')
      .pipe(map((r) => r.matches)),
    { initialValue: false },
  );

  protected readonly nav_items = [
    { link: '/dashboard', icon: 'space_dashboard', label: 'الرئيسية' },
    { link: '/dishes', icon: 'restaurant_menu', label: 'الأكلات' },
    { link: '/ai-dishes', icon: 'auto_awesome', label: 'أكلات الذكاء الاصطناعي' },
    { link: '/ingredients', icon: 'egg_alt', label: 'المكونات' },
    { link: '/searches', icon: 'manage_search', label: 'اللي الناس دوّرت عليه' },
    { link: '/ratings', icon: 'reviews', label: 'التقييمات' },
    { link: '/settings', icon: 'settings', label: 'الإعدادات' },
  ];

  protected readonly title = computed(() => this.auth.username());

  logout(): void {
    this.auth.logout();
    void this.router.navigate(['/login']);
  }
}
