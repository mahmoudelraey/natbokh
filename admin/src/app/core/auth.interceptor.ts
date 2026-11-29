import { HttpErrorResponse, HttpInterceptorFn } from '@angular/common/http';
import { inject } from '@angular/core';
import { Router } from '@angular/router';
import { catchError, throwError } from 'rxjs';

import { AuthService } from './auth.service';

/** Adds the admin credentials to admin API calls; sends you to login on 401. */
export const authInterceptor: HttpInterceptorFn = (req, next) => {
  const auth = inject(AuthService);
  const router = inject(Router);
  const isAdminCall = req.url.startsWith('/api/v1/admin');
  const token = auth.token();

  const request =
    isAdminCall && token && !req.headers.has('Authorization')
      ? req.clone({ setHeaders: { Authorization: token } })
      : req;

  return next(request).pipe(
    catchError((err: unknown) => {
      const isLoginCheck = req.url.endsWith('/api/v1/admin/me');
      if (err instanceof HttpErrorResponse && err.status === 401 && isAdminCall && !isLoginCheck) {
        auth.logout();
        void router.navigate(['/login']);
      }
      return throwError(() => err);
    }),
  );
};
