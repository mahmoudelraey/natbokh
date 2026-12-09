import { Component, forwardRef, inject, input, signal } from '@angular/core';
import { ControlValueAccessor, NG_VALUE_ACCESSOR } from '@angular/forms';
import { MatButtonModule } from '@angular/material/button';
import { MatIconModule } from '@angular/material/icon';
import { MatProgressSpinnerModule } from '@angular/material/progress-spinner';

import { AdminApi } from '../core/admin-api.service';
import { errorMessage } from '../core/errors';
import { ImageKind } from '../core/models';

/** Bigger photos are shrunk in the browser before upload (faster app, smaller folder). */
const MAX_SIDE = 1400;
const MAX_BYTES = 5 * 1024 * 1024;

/**
 * Upload / change / remove one photo. The value is the photo's address
 * (/api/v1/images/…, saved by the backend in its images folder), or '' for none.
 * Works with formControlName and ngModel; the address is only kept when the form is saved.
 */
@Component({
  selector: 'app-image-picker',
  imports: [MatButtonModule, MatIconModule, MatProgressSpinnerModule],
  providers: [{ provide: NG_VALUE_ACCESSOR, useExisting: forwardRef(() => ImagePicker), multi: true }],
  template: `
    <div class="picker" [class.wide]="wide()">
      <div class="preview" [class.empty]="!value()">
        @if (busy()) {
          <mat-spinner diameter="32" />
        } @else if (previewUrl(); as url) {
          <img [src]="url" [alt]="label()" />
        } @else if (value()) {
          <span class="muted small" dir="ltr">{{ value() }}</span>
        } @else {
          <mat-icon>image</mat-icon>
          <span class="muted small">{{ emptyText() }}</span>
        }
      </div>
      <div class="side">
        <div class="label">{{ label() }}</div>
        @if (hint()) {
          <div class="muted small">{{ hint() }}</div>
        }
        <div class="buttons">
          <button matButton="tonal" type="button" [disabled]="busy() || disabled()" (click)="file.click()">
            <mat-icon>upload</mat-icon> {{ value() ? 'غيّر الصورة' : 'ارفع صورة' }}
          </button>
          @if (value()) {
            <button matButton type="button" [disabled]="busy() || disabled()" (click)="clear()">
              <mat-icon>delete</mat-icon> شيلها
            </button>
          }
        </div>
        @if (error()) {
          <div class="error" role="alert">{{ error() }}</div>
        }
      </div>
      <input #file type="file" accept="image/jpeg,image/png,image/webp" hidden (change)="picked(file)" />
    </div>
  `,
  styles: `
    .picker { display: flex; gap: 14px; align-items: center; padding: 6px 0; }
    .preview {
      width: 104px; height: 104px; flex: none; border-radius: 16px; overflow: hidden;
      display: grid; place-items: center; text-align: center; gap: 2px; padding: 4px;
      background: var(--mat-sys-surface-container); border: 1px solid var(--mat-sys-outline-variant);
    }
    .wide .preview { width: 168px; height: 104px; }
    .preview img { width: 100%; height: 100%; object-fit: cover; }
    .preview.empty mat-icon { color: var(--mat-sys-outline); }
    .side { display: grid; gap: 6px; min-width: 0; }
    .label { font-weight: 600; }
    .buttons { display: flex; flex-wrap: wrap; gap: 6px; }
    .small { font-size: 12px; word-break: break-all; }
    .error { color: var(--mat-sys-error); font-size: 13px; }
  `,
})
export class ImagePicker implements ControlValueAccessor {
  private readonly api = inject(AdminApi);

  readonly kind = input.required<ImageKind>();
  readonly label = input('الصورة');
  readonly hint = input('');
  readonly emptyText = input('مفيش صورة');
  /** Landscape preview (recipe header photo). */
  readonly wide = input(false);

  protected readonly value = signal('');
  protected readonly busy = signal(false);
  protected readonly disabled = signal(false);
  protected readonly error = signal<string | null>(null);

  private onChange: (v: string) => void = () => {};
  private onTouched: () => void = () => {};

  /** Uploaded photos are served by the API; "assets/…" pictures only exist inside the app. */
  protected previewUrl(): string | null {
    const v = this.value();
    return v.startsWith('/api/') || v.startsWith('http') ? v : null;
  }

  writeValue(v: string | null): void {
    this.value.set(v ?? '');
  }

  registerOnChange(fn: (v: string) => void): void {
    this.onChange = fn;
  }

  registerOnTouched(fn: () => void): void {
    this.onTouched = fn;
  }

  setDisabledState(disabled: boolean): void {
    this.disabled.set(disabled);
  }

  protected clear(): void {
    this.set('');
  }

  protected async picked(input: HTMLInputElement): Promise<void> {
    const original = input.files?.[0];
    input.value = ''; // picking the same file again still fires (change)
    if (!original) return;
    this.error.set(null);
    if (!/^image\/(jpeg|png|webp)$/.test(original.type)) {
      this.error.set('الصورة لازم تكون JPG أو PNG أو WebP');
      return;
    }
    this.busy.set(true);
    let file: Blob = original;
    try {
      file = await shrink(original);
    } catch {
      // Couldn't read it in the browser: send the original, the server checks it.
    }
    if (file.size > MAX_BYTES) {
      this.busy.set(false);
      this.error.set('الصورة كبيرة قوي، أقصى حاجة ٥ ميجا');
      return;
    }
    this.api.uploadImage(this.kind(), file, original.name).subscribe({
      next: ({ url }) => {
        this.busy.set(false);
        this.set(url);
      },
      error: (e: unknown) => {
        this.busy.set(false);
        this.error.set(errorMessage(e));
      },
    });
  }

  private set(v: string): void {
    this.value.set(v);
    this.onChange(v);
    this.onTouched();
  }
}

/**
 * Shrinks a big photo to MAX_SIDE on its longer side. PNG/WebP become WebP (keeps a
 * transparent background), JPEG stays JPEG. Small photos are sent as they are.
 */
async function shrink(file: File): Promise<Blob> {
  const bitmap = await createImageBitmap(file);
  const scale = Math.min(1, MAX_SIDE / Math.max(bitmap.width, bitmap.height));
  if (scale === 1 && file.size <= 1024 * 1024) {
    bitmap.close();
    return file;
  }
  const canvas = document.createElement('canvas');
  canvas.width = Math.round(bitmap.width * scale);
  canvas.height = Math.round(bitmap.height * scale);
  canvas.getContext('2d')!.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
  bitmap.close();
  const type = file.type === 'image/jpeg' ? 'image/jpeg' : 'image/webp';
  const blob = await new Promise<Blob | null>((resolve) => canvas.toBlob(resolve, type, 0.86));
  // Browsers that can't write WebP return PNG, which is fine too.
  return blob && blob.size < file.size ? blob : file;
}
