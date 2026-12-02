import { HttpClient } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';

import {
  AdminAiDish,
  AdminIngredient,
  AiDishStatus,
  Dish,
  DishRequest,
  IngredientRequest,
  Stats,
  AiProviderRequest,
  SettingsUpdate,
  SettingsView,
} from './models';

/**
 * Calls the same backend as the mobile app.
 * URLs are relative: `ng serve` proxies /api to http://localhost:8080 (proxy.conf.json),
 * and in production the admin is served from the same domain as the API.
 */
@Injectable({ providedIn: 'root' })
export class AdminApi {
  private readonly http = inject(HttpClient);
  private readonly base = '/api/v1/admin';

  stats(): Observable<Stats> {
    return this.http.get<Stats>(`${this.base}/stats`);
  }

  // ---- Dishes ----

  dishes(): Observable<Dish[]> {
    return this.http.get<Dish[]>(`${this.base}/dishes`);
  }

  dish(id: string): Observable<Dish> {
    return this.http.get<Dish>(`${this.base}/dishes/${encodeURIComponent(id)}`);
  }

  createDish(body: DishRequest): Observable<Dish> {
    return this.http.post<Dish>(`${this.base}/dishes`, body);
  }

  updateDish(id: string, body: DishRequest): Observable<Dish> {
    return this.http.put<Dish>(`${this.base}/dishes/${encodeURIComponent(id)}`, body);
  }

  setDishActive(id: string, active: boolean): Observable<Dish> {
    return this.http.patch<Dish>(`${this.base}/dishes/${encodeURIComponent(id)}/active`, { active });
  }

  deleteDish(id: string): Observable<void> {
    return this.http.delete<void>(`${this.base}/dishes/${encodeURIComponent(id)}`);
  }

  // ---- Ingredients ----

  ingredients(): Observable<AdminIngredient[]> {
    return this.http.get<AdminIngredient[]>(`${this.base}/ingredients`);
  }

  createIngredient(body: IngredientRequest): Observable<AdminIngredient> {
    return this.http.post<AdminIngredient>(`${this.base}/ingredients`, body);
  }

  updateIngredient(id: number, body: IngredientRequest): Observable<AdminIngredient> {
    return this.http.put<AdminIngredient>(`${this.base}/ingredients/${id}`, body);
  }

  deleteIngredient(id: number): Observable<void> {
    return this.http.delete<void>(`${this.base}/ingredients/${id}`);
  }

  // ---- AI dishes ----

  aiDishes(status?: AiDishStatus): Observable<AdminAiDish[]> {
    const query = status ? `?status=${status}` : '';
    return this.http.get<AdminAiDish[]>(`${this.base}/ai-dishes${query}`);
  }

  setAiDishStatus(id: string, status: AiDishStatus): Observable<void> {
    return this.http.patch<void>(`${this.base}/ai-dishes/${encodeURIComponent(id)}/status`, { status });
  }

  deleteAiDish(id: string): Observable<void> {
    return this.http.delete<void>(`${this.base}/ai-dishes/${encodeURIComponent(id)}`);
  }

  // ---- الإعدادات ----

  settings(): Observable<SettingsView> {
    return this.http.get<SettingsView>(`${this.base}/settings`);
  }

  updateSettings(body: SettingsUpdate): Observable<SettingsView> {
    return this.http.put<SettingsView>(`${this.base}/settings`, body);
  }

  addProvider(body: AiProviderRequest): Observable<SettingsView> {
    return this.http.post<SettingsView>(`${this.base}/settings/providers`, body);
  }

  updateProvider(id: string, body: AiProviderRequest): Observable<SettingsView> {
    return this.http.put<SettingsView>(`${this.base}/settings/providers/${encodeURIComponent(id)}`, body);
  }

  deleteProvider(id: string): Observable<SettingsView> {
    return this.http.delete<SettingsView>(`${this.base}/settings/providers/${encodeURIComponent(id)}`);
  }
}
