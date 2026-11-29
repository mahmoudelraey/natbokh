# نطبخ إيه النهارده؟ (natbokh)

```
natbokh/
├── mobile/    Flutter app (Android + iOS), Arabic RTL, light/dark
├── admin/     Angular admin panel: add/edit/hide dishes and ingredients
└── backend/   Spring Boot 3.5 API + PostgreSQL (Flyway), used by both
```

## Run everything locally

Optional, for ✨ AI suggestions (all free): set `GROQ_API_KEY` and/or `GEMINI_API_KEY`
before starting the API, and/or run Ollama locally (`ollama pull qwen3:8b`).
They are asked in parallel; see `backend/README.md`.

```powershell
# 1) Database + API
cd C:\personal\projects\natbokh\backend
docker compose up -d
mvn spring-boot:run          # http://localhost:8080/swagger-ui.html

# 2) App (new terminal)
cd C:\personal\projects\natbokh\mobile
flutter pub get
flutter run -d chrome        # or an emulator: --dart-define=API_URL=http://10.0.2.2:8080
```

```powershell
# 3) Admin panel (new terminal) -> http://localhost:4200  (admin / natbokh-admin)
cd C:\personal\projects\natbokh\admin
npm install
npm start
```

The app works without the backend too (it falls back to its built-in recipes).

See `mobile/README.md` and `backend/README.md` for details.

## Deploy

One DigitalOcean Droplet with Docker (Postgres + API + admin behind Caddy):
see `deploy/README.md`.
