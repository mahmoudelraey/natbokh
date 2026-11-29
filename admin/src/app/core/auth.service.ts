import { HttpClient } from '@angular/common/http';
import { Injectable, computed, inject, signal } from '@angular/core';
import { Observable, map, tap } from 'rxjs';

const TOKEN_KEY = 'natbokh.admin.token';
const USER_KEY = 'natbokh.admin.user';

/**
 * HTTP Basic login against the backend's admin account.
 * The credentials live in sessionStorage only (cleared when the tab closes).
 */
@Injectable({ providedIn: 'root' })
export class AuthService {
  private readonly http = inject(HttpClient);

  readonly token = signal<string | null>(sessionStorage.getItem(TOKEN_KEY));
  readonly username = signal<string | null>(sessionStorage.getItem(USER_KEY));
  readonly isLoggedIn = computed(() => this.token() !== null);

  login(username: string, password: string): Observable<void> {
    const token = 'Basic ' + toBase64(`${username}:${password}`);
    return this.http
      .get<{ username: string }>('/api/v1/admin/me', { headers: { Authorization: token } })
      .pipe(
        tap((me) => {
          sessionStorage.setItem(TOKEN_KEY, token);
          sessionStorage.setItem(USER_KEY, me.username);
          this.token.set(token);
          this.username.set(me.username);
        }),
        map(() => undefined),
      );
  }

  logout(): void {
    sessionStorage.removeItem(TOKEN_KEY);
    sessionStorage.removeItem(USER_KEY);
    this.token.set(null);
    this.username.set(null);
  }
}

/** UTF-8 safe base64 (btoa alone breaks on non-ASCII passwords). */
function toBase64(text: string): string {
  const bytes = new TextEncoder().encode(text);
  let binary = '';
  bytes.forEach((b) => (binary += String.fromCharCode(b)));
  return btoa(binary);
}
