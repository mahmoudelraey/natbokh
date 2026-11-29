# natbokh / admin

Angular 22 + Angular Material admin panel for **نطبخ إيه النهارده؟**.
Adds, edits, hides and deletes the dishes and ingredients the mobile app shows.
Arabic RTL, light/dark mode.

## Run

```powershell
# backend must be running on :8080 (see ../backend)
cd C:\personal\projects\natbokh\admin
npm install
npm start          # = ng serve -> http://localhost:4200
```

Login (local defaults from the backend's `application.yml`):

- username: `admin`
- password: `natbokh-admin`

Change them with env vars before starting the backend:
`$env:ADMIN_USERNAME="..."; $env:ADMIN_PASSWORD="..."; mvn spring-boot:run`

`ng serve` forwards `/api` to `http://localhost:8080` (`proxy.conf.json`), so there is
no CORS setup to worry about in development.

## Pages

- **الرئيسية**: counts of dishes, ingredients, and dishes per meal (warns when a meal has fewer than 3).
- **الأكلات**: search, show/hide in the app (toggle), edit, delete.
- **أكلة جديدة / تعديل**: name, code (slug), meals, moods, time, servings, level,
  recipe ingredients (with order), steps with timer and the ingredients each step uses,
  card colors with a live preview of the mobile card, image paths.
- **أكلات الذكاء الاصطناعي**: dishes saved from AI answers, filtered by status
  (مستنية / موثوقة / مرفوضة / مخفية), with times suggested, real completions and 👍/👎.
  View the recipe, approve it for everyone, reject, hide, or delete. Your choice is
  locked against the automatic rules (🔒); "رجّعها للقواعد التلقائية" unlocks it.
- **المكونات**: emoji, name, other names for voice input, "choice chip" vs "staple",
  order; delete is blocked while a recipe still uses the ingredient.

Changes show up in the mobile app the next time it opens (it loads the catalog on start).

## Structure

```
src/app/
  core/       models, AdminApi (HTTP), AuthService (Basic login), interceptor, guard, theme
  layout/     shell (sidenav + toolbar)
  pages/      login, dashboard, dishes (list + editor), ai-dishes (review), ingredients (list + dialog)
  shared/     confirm dialog
```

## Production

`npm run build` -> `dist/admin/browser`. Serve it from the same domain as the API
(e.g. behind Nginx with `/api` proxied to Spring Boot) and use HTTPS, since the
admin login is HTTP Basic.
