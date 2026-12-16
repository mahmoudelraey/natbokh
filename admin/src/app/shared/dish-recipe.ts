import { Component, input } from '@angular/core';

import { Dish, MEAL_LABEL, MOOD_LABEL } from '../core/models';

/** A dish's meals, moods, ingredients and steps, read only. */
@Component({
  selector: 'app-dish-recipe',
  template: `
    <div class="tags">
      @for (m of dish().meals; track m) {
        <span class="tag lime">{{ mealLabel[m] }}</span>
      }
      @for (m of dish().moods; track m) {
        <span class="tag">{{ moodLabel[m] }}</span>
      }
    </div>

    <h3>المكونات</h3>
    <ul>
      @for (i of dish().ingredients; track i.name) {
        <li>{{ i.name }} — {{ i.qty }} {{ i.unit }}</li>
      }
    </ul>

    <h3>الخطوات</h3>
    <ol>
      @for (s of dish().steps; track $index) {
        <li>
          {{ s.text }}
          @if (s.seconds > 0) {
            <span class="muted">({{ time(s.seconds) }})</span>
          }
        </li>
      }
    </ol>
  `,
  styles: `
    h3 { margin: 18px 0 6px; font-size: 16px; }
    li { margin-bottom: 4px; line-height: 1.6; }
  `,
})
export class DishRecipe {
  readonly dish = input.required<Dish>();
  protected readonly mealLabel = MEAL_LABEL;
  protected readonly moodLabel = MOOD_LABEL;

  protected time(seconds: number): string {
    return seconds < 60 ? `${seconds} ث` : `${Math.round(seconds / 60)} د`;
  }
}
