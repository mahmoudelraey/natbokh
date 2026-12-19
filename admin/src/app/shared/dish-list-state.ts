import { Injectable, computed, signal } from '@angular/core';
import { PageEvent } from '@angular/material/paginator';

import { AiDishStatus, Dish, Meal, Mood } from '../core/models';
import { matchesQuery } from './search';

/**
 * Search, filters and page of a dishes list. Kept outside the page, so opening a dish
 * and coming back returns to the same place.
 */
abstract class ListState {
  readonly query = signal('');
  readonly meal = signal<Meal | null>(null);
  readonly mood = signal<Mood | null>(null);
  readonly pageSize = signal(20);
  private readonly pageIndex = signal(0);

  readonly hasFilters = computed(() => !!(this.query().trim() || this.meal() || this.mood()));

  // A new search or filter starts again from the first page.
  setQuery(value: string): void {
    this.query.set(value);
    this.firstPage();
  }

  setMeal(value: Meal | null): void {
    this.meal.set(value);
    this.firstPage();
  }

  setMood(value: Mood | null): void {
    this.mood.set(value);
    this.firstPage();
  }

  clear(): void {
    this.query.set('');
    this.meal.set(null);
    this.mood.set(null);
    this.firstPage();
  }

  setPage(e: PageEvent): void {
    this.pageIndex.set(e.pageIndex);
    this.pageSize.set(e.pageSize);
  }

  firstPage(): void {
    this.pageIndex.set(0);
  }

  /** The dish fits the meal, the mood and the search (name, description, ingredients, code). */
  matches(d: Dish): boolean {
    const meal = this.meal();
    const mood = this.mood();
    return (
      (!meal || !!d.meals?.includes(meal)) &&
      (!mood || !!d.moods?.includes(mood)) &&
      matchesQuery(this.query(), d.name, d.subtitle, d.id, ...d.ingredients.map((i) => i.name))
    );
  }

  /** The current page, or the last one when the list got shorter (e.g. after a delete). */
  page(total: number): number {
    return Math.min(this.pageIndex(), Math.max(0, Math.ceil(total / this.pageSize()) - 1));
  }

  slice<T>(list: T[]): T[] {
    const start = this.page(list.length) * this.pageSize();
    return list.slice(start, start + this.pageSize());
  }
}

/** The "الأكلات" page. */
@Injectable({ providedIn: 'root' })
export class DishListState extends ListState {}

/** The "أكلات الذكاء الاصطناعي" page, with its status tab. */
@Injectable({ providedIn: 'root' })
export class AiDishListState extends ListState {
  readonly status = signal<AiDishStatus | 'ALL' | 'IN_CATALOG'>('PENDING');

  setStatus(value: AiDishStatus | 'ALL' | 'IN_CATALOG'): void {
    this.status.set(value);
    this.firstPage();
  }
}

export type DishFilterState = ListState;
