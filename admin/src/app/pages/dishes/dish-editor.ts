import { Component, computed, inject, input, OnInit, signal } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import {
  AbstractControl,
  FormArray,
  FormBuilder,
  FormGroup,
  ReactiveFormsModule,
  ValidationErrors,
  Validators,
} from '@angular/forms';
import { MatButtonModule } from '@angular/material/button';
import { MatChipsModule } from '@angular/material/chips';
import { MatFormFieldModule } from '@angular/material/form-field';
import { MatIconModule } from '@angular/material/icon';
import { MatInputModule } from '@angular/material/input';
import { MatProgressBarModule } from '@angular/material/progress-bar';
import { MatSelectModule } from '@angular/material/select';
import { MatSlideToggleModule } from '@angular/material/slide-toggle';
import { MatSnackBar } from '@angular/material/snack-bar';
import { MatTooltipModule } from '@angular/material/tooltip';
import { Router, RouterLink } from '@angular/router';
import { forkJoin, of, startWith } from 'rxjs';

import { AdminApi } from '../../core/admin-api.service';
import { errorMessage } from '../../core/errors';
import { ImagePicker } from '../../shared/image-picker';
import {
  AdminIngredient,
  Dish,
  DishRequest,
  LEVELS,
  Meal,
  MEALS,
  Mood,
  MOODS,
  UNITS,
} from '../../core/models';

const HEX = /^#[0-9A-Fa-f]{6}$/;

const nonEmpty = (c: AbstractControl): ValidationErrors | null =>
  Array.isArray(c.value) && c.value.length > 0 ? null : { required: true };

@Component({
  selector: 'app-dish-editor',
  imports: [
    ReactiveFormsModule,
    RouterLink,
    MatFormFieldModule,
    MatInputModule,
    MatSelectModule,
    MatChipsModule,
    MatButtonModule,
    MatIconModule,
    MatSlideToggleModule,
    MatTooltipModule,
    MatProgressBarModule,
    ImagePicker,
  ],
  templateUrl: './dish-editor.html',
  styleUrl: './dish-editor.scss',
})
export class DishEditorPage implements OnInit {
  /** Route param (:id). Undefined on /dishes/new. */
  readonly id = input<string>();

  private readonly fb = inject(FormBuilder).nonNullable;
  private readonly api = inject(AdminApi);
  private readonly router = inject(Router);
  private readonly snack = inject(MatSnackBar);

  protected readonly meals = MEALS;
  protected readonly moods = MOODS;
  protected readonly levels = LEVELS;
  protected readonly units = UNITS;

  protected readonly isNew = computed(() => !this.id());
  protected readonly loading = signal(true);
  protected readonly saving = signal(false);
  protected readonly ingredients = signal<AdminIngredient[]>([]);

  protected readonly form = this.fb.group({
    name: ['', [Validators.required, Validators.maxLength(120)]],
    subtitle: ['', Validators.maxLength(160)],
    /** Other names, separated by "،" or ",". */
    aliases: [''],
    minutes: [30, [Validators.required, Validators.min(1), Validators.max(1440)]],
    level: ['سهلة', Validators.required],
    baseServings: [4, [Validators.required, Validators.min(1), Validators.max(50)]],
    meals: this.fb.control<Meal[]>([], nonEmpty),
    moods: this.fb.control<Mood[]>([]),
    cardColor: ['#FF7A59', [Validators.required, Validators.pattern(HEX)]],
    baseColor: ['#F4D9A6', [Validators.required, Validators.pattern(HEX)]],
    toppingColor: ['#B5652B', [Validators.required, Validators.pattern(HEX)]],
    // One photo for the card and the recipe page (the API still has both fields).
    image: [''],
    active: [true],
    lines: this.fb.array<FormGroup>([], Validators.minLength(1)),
    steps: this.fb.array<FormGroup>([], Validators.minLength(1)),
  });

  /** Live values for the preview card. */
  private readonly value = toSignal(
    this.form.valueChanges.pipe(startWith(this.form.getRawValue())),
    { initialValue: this.form.getRawValue() },
  );
  protected readonly preview = computed(() => {
    const v = this.value();
    const lineCount = (v.lines ?? []).length;
    return {
      name: v.name || 'اسم الأكلة',
      minutes: v.minutes ?? 0,
      servings: v.baseServings ?? 0,
      level: v.level ?? '',
      cardColor: HEX.test(v.cardColor ?? '') ? v.cardColor! : '#FF7A59',
      baseColor: HEX.test(v.baseColor ?? '') ? v.baseColor! : '#F4D9A6',
      toppingColor: HEX.test(v.toppingColor ?? '') ? v.toppingColor! : '#B5652B',
      lineCount,
    };
  });

  /** Ingredient names chosen in the recipe (for the step "uses" picker). */
  protected readonly lineNames = computed(() =>
    ((this.value().lines ?? []) as { name?: string }[])
      .map((l) => String(l?.name ?? ''))
      .filter((n) => n.length > 0),
  );

  get lines(): FormArray<FormGroup> {
    return this.form.controls.lines;
  }

  get steps(): FormArray<FormGroup> {
    return this.form.controls.steps;
  }

  ngOnInit(): void {
    const id = this.id();
    forkJoin({
      ingredients: this.api.ingredients(),
      dish: id ? this.api.dish(id) : of(null),
    }).subscribe({
      next: ({ ingredients, dish }) => {
        this.ingredients.set(ingredients);
        if (dish) {
          this.fill(dish);
        } else {
          this.addLine();
          this.addStep();
        }
        this.loading.set(false);
      },
      error: (e: unknown) => {
        this.loading.set(false);
        this.snack.open(errorMessage(e), 'تمام', { duration: 6000 });
      },
    });
  }

  // ---- Form arrays ----

  addLine(name = '', qty = 1, unit = 'حبة'): void {
    this.lines.push(
      this.fb.group({
        name: [name, Validators.required],
        qty: [qty, [Validators.required, Validators.min(0.01)]],
        unit: [unit, [Validators.required, Validators.maxLength(30)]],
      }),
    );
  }

  addStep(text = '', seconds = 0, uses: string[] = []): void {
    this.steps.push(
      this.fb.group({
        text: [text, [Validators.required, Validators.maxLength(500)]],
        minutes: [Math.round((seconds / 60) * 10) / 10, [Validators.min(0), Validators.max(1440)]],
        uses: this.fb.control<string[]>(uses),
      }),
    );
  }

  move(array: FormArray, index: number, delta: number): void {
    const target = index + delta;
    if (target < 0 || target >= array.length) return;
    const control = array.at(index);
    array.removeAt(index);
    array.insert(target, control);
  }

  remove(array: FormArray, index: number): void {
    array.removeAt(index);
  }

  emojiFor(name: string): string {
    return this.ingredients().find((i) => i.name === name)?.emoji ?? '';
  }

  // ---- Load / save ----

  private fill(d: Dish): void {
    this.form.patchValue({
      name: d.name,
      subtitle: d.subtitle ?? '',
      aliases: (d.aliases ?? []).join('، '),
      minutes: d.minutes,
      level: d.level,
      baseServings: d.baseServings,
      meals: d.meals,
      moods: d.moods,
      cardColor: d.cardColor,
      baseColor: d.baseColor,
      toppingColor: d.toppingColor,
      // Older dishes may have two photos: the wide one is kept.
      image: d.heroImage ?? d.cardImage ?? '',
      active: d.active,
    });
    this.lines.clear();
    d.ingredients.forEach((l) => this.addLine(l.name, l.qty, l.unit));
    this.steps.clear();
    d.steps.forEach((s) => this.addStep(s.text, s.seconds, s.uses));
  }

  save(): void {
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      this.snack.open('فيه حقول ناقصة أو غلط، اتعلّمت بالأحمر', 'تمام', { duration: 4000 });
      return;
    }
    const v = this.form.getRawValue();
    const body: DishRequest = {
      // A new dish gets its code from the server; an existing one keeps its own.
      ...(this.isNew() ? {} : { id: this.id()! }),
      name: v.name.trim(),
      subtitle: v.subtitle.trim(),
      aliases: v.aliases
        .split(/[،,]/)
        .map((a) => a.trim())
        .filter(Boolean),
      minutes: Number(v.minutes),
      level: v.level,
      baseServings: Number(v.baseServings),
      meals: v.meals,
      moods: v.moods,
      cardColor: v.cardColor.toUpperCase(),
      baseColor: v.baseColor.toUpperCase(),
      toppingColor: v.toppingColor.toUpperCase(),
      cardImage: v.image.trim(),
      heroImage: v.image.trim(),
      active: v.active,
      ingredients: (this.lines.getRawValue() as { name: string; qty: number; unit: string }[]).map(
        (l) => ({ name: l.name, qty: Number(l.qty), unit: l.unit.trim() }),
      ),
      steps: (this.steps.getRawValue() as { text: string; minutes: number; uses: string[] }[]).map(
        (s) => ({
          text: s.text.trim(),
          seconds: Math.round(Number(s.minutes || 0) * 60),
          uses: Array.isArray(s.uses) ? s.uses : [],
        }),
      ),
    };

    this.saving.set(true);
    const request = this.isNew()
      ? this.api.createDish(body)
      : this.api.updateDish(this.id()!, body);
    request.subscribe({
      next: (saved) => {
        this.saving.set(false);
        this.snack.open(`اتحفظت "${saved.name}"`, undefined, { duration: 2500 });
        void this.router.navigate(['/dishes']);
      },
      error: (e: unknown) => {
        this.saving.set(false);
        this.snack.open(errorMessage(e), 'تمام', { duration: 7000 });
      },
    });
  }
}
