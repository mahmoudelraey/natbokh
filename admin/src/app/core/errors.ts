import { HttpErrorResponse } from '@angular/common/http';

/** Turns an API error (Spring ProblemDetail) into a message for the user. */
export function errorMessage(err: unknown): string {
  if (err instanceof HttpErrorResponse) {
    if (err.status === 0) {
      return 'السيرفر مش شغال أو مش قادرين نوصله. اتأكد إن الـ backend شغال على 8080.';
    }
    const body = err.error as { detail?: string; title?: string } | null;
    if (err.status === 400 && body?.detail === 'Invalid request content.') {
      return 'فيه بيانات ناقصة أو غلط. راجع الحقول المعلّمة.';
    }
    return body?.detail ?? body?.title ?? `حصل خطأ (${err.status})`;
  }
  return 'حصل خطأ غير متوقع';
}
