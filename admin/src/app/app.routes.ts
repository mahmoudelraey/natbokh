import { Routes } from '@angular/router';

import { authGuard } from './core/auth.guard';

export const routes: Routes = [
  {
    path: 'login',
    loadComponent: () => import('./pages/login/login').then((m) => m.LoginPage),
    title: 'تسجيل الدخول · نطبخ إيه',
  },
  {
    path: '',
    canActivate: [authGuard],
    loadComponent: () => import('./layout/shell').then((m) => m.Shell),
    children: [
      { path: '', pathMatch: 'full', redirectTo: 'dashboard' },
      {
        path: 'dashboard',
        loadComponent: () => import('./pages/dashboard/dashboard').then((m) => m.DashboardPage),
        title: 'الرئيسية · نطبخ إيه',
      },
      {
        path: 'dishes',
        loadComponent: () => import('./pages/dishes/dish-list').then((m) => m.DishListPage),
        title: 'الأكلات · نطبخ إيه',
      },
      {
        path: 'dishes/new',
        loadComponent: () => import('./pages/dishes/dish-editor').then((m) => m.DishEditorPage),
        title: 'أكلة جديدة · نطبخ إيه',
      },
      {
        path: 'dishes/:id',
        loadComponent: () => import('./pages/dishes/dish-editor').then((m) => m.DishEditorPage),
        title: 'تعديل أكلة · نطبخ إيه',
      },
      {
        path: 'ai-dishes',
        loadComponent: () =>
          import('./pages/ai-dishes/ai-dish-list').then((m) => m.AiDishListPage),
        title: 'أكلات الذكاء الاصطناعي · نطبخ إيه',
      },
      {
        path: 'searches',
        loadComponent: () => import('./pages/searches/search-miss-list').then((m) => m.SearchMissListPage),
        title: 'اللي الناس دوّرت عليه · نطبخ إيه',
      },
      {
        path: 'ratings',
        loadComponent: () => import('./pages/ratings/rating-list').then((m) => m.RatingListPage),
        title: 'التقييمات · نطبخ إيه',
      },
      {
        path: 'settings',
        loadComponent: () => import('./pages/settings/settings').then((m) => m.SettingsPage),
        title: 'الإعدادات · نطبخ إيه',
      },
      {
        path: 'ingredients',
        loadComponent: () =>
          import('./pages/ingredients/ingredient-list').then((m) => m.IngredientListPage),
        title: 'المكونات · نطبخ إيه',
      },
    ],
  },
  { path: '**', redirectTo: '' },
];
