# natbokh / backend

Spring Boot 3.5 + PostgreSQL backend for the **نطبخ إيه النهارده؟** app.

## Run locally

```powershell
cd C:\personal\projects\natbokh\backend

# 1) Start PostgreSQL (Docker Desktop must be running)
docker compose up -d

# 2) Run the API (or open the folder in IntelliJ and run NatbokhApiApplication)
mvn spring-boot:run
```

On first start Flyway creates the tables and loads the 8 sample dishes.

- Swagger UI: http://localhost:8080/swagger-ui.html
- Health: http://localhost:8080/actuator/health

No Docker? Create a database `natbokh` (user/password `natbokh`) in any PostgreSQL
and point the app at it:
`$env:DB_URL="jdbc:postgresql://localhost:5432/natbokh"; mvn spring-boot:run`

## Endpoints

| Method | Path | What it returns |
|---|---|---|
| GET | `/api/v1/ingredients` | Chips + staples, with emoji and spoken aliases (دجاج → فراخ) |
| GET | `/api/v1/dishes` | Full catalog: ingredients, steps, moods, meals, colors, images |
| GET | `/api/v1/dishes/{id}` | One dish |
| POST | `/api/v1/suggestions` | Ranked dishes for what the user has |

Example:

```bash
curl -X POST http://localhost:8080/api/v1/suggestions \
  -H "Content-Type: application/json" \
  -d '{"ingredients":["فراخ","رز","بصل","طماطم"],"mood":"FAMILY","meal":"LUNCH"}'
```

Ranking (`SuggestionRanker`, unit-tested): keep the requested meal, ignore staples
(زيت، ملح، مية، كمون), keep dishes missing at most 2 ingredients, then mood match
first, fewest missing, fastest.

The app downloads `/dishes` and `/ingredients` once and ranks offline, so tapping
chips feels instant. `/suggestions` uses the same rules for later use (web, a
bigger catalog, personalization).

## Admin API (used by ../admin)

Everything under `/api/v1/admin/**` needs the admin login (HTTP Basic, role ADMIN).
The public GET endpoints the mobile app uses stay open.

| Method | Path | |
|---|---|---|
| GET | `/api/v1/admin/me` | Check login |
| GET | `/api/v1/admin/stats` | Counts for the dashboard |
| GET / POST | `/api/v1/admin/ingredients` | List (with usage count) / create |
| PUT / DELETE | `/api/v1/admin/ingredients/{id}` | Edit / delete (409 if a recipe uses it) |
| GET / POST | `/api/v1/admin/dishes` | List incl. hidden / create |
| GET / PUT / DELETE | `/api/v1/admin/dishes/{id}` | Read / replace / delete |
| PATCH | `/api/v1/admin/dishes/{id}/active` | Show or hide in the app: `{"active": false}` |

Login defaults (local only): `admin` / `natbokh-admin`. Override with
`ADMIN_USERNAME` and `ADMIN_PASSWORD`. Use HTTPS outside your machine.

Hidden dishes (`active = false`) disappear from `/api/v1/dishes` and from the app,
but stay in the database.

## AI suggestions (free, several providers in parallel)

"اقتراحات ذكية" sends the user's ingredients to **every AI provider that still has free
quota, at the same time**, and the app shows each provider's dishes as soon as they arrive:

| Provider | Why | Key |
|---|---|---|
| Groq (`openai/gpt-oss-120b`) | fast, ~1,000 free requests/day | https://console.groq.com/keys |
| Gemini (`gemini-flash-lite-latest`) | best Arabic, ~500 free requests/day | https://aistudio.google.com/apikey |
| Cloudflare Workers AI (`@cf/openai/gpt-oss-120b`) | free daily allowance (10,000 neurons/day) | Account ID + API token (Workers AI): https://dash.cloudflare.com/profile/api-tokens |
| Cerebras (`gpt-oss-120b`) | very fast, **paid** after a $5 trial credit | https://cloud.cerebras.ai |
| Ollama (local, `qwen3:4b`) | free and unlimited, slow without a GPU | — |

A provider is used only when it is configured (has a key / is enabled). When one answers
**429** (free limit used up), it is paused (Retry-After, or 1 hour for daily limits) and
skipped until then. `daily-limit` also stops it before the provider's own limit.

Locally, put the keys in `backend/config/application.properties` (git-ignored, never in Docker;
Spring Boot reads `./config/` automatically when you run from `backend/`):

```properties
GROQ_API_KEY=gsk_...
GEMINI_API_KEY=...
CLOUDFLARE_ACCOUNT_ID=...
CLOUDFLARE_API_TOKEN=...
```

or set them as environment variables:

```powershell
$env:GROQ_API_KEY="gsk_..."
$env:GEMINI_API_KEY="AIza..."
# optional: $env:OLLAMA_ENABLED="false"   (always turn Ollama off on a server)
mvn spring-boot:run
```

Check the providers (admin login): `curl -u admin:natbokh-admin http://localhost:8080/api/v1/admin/ai/status`
— each provider shows `ready` or a `reason`. The public `/api/v1/ai/status` only says `{"available": true}`:
the app never sees which AI services or models we use (job results carry `source: ai|saved|trusted`,
and dish ids don't contain provider names).

| Method | Path | |
|---|---|---|
| GET | `/api/v1/ai/status` | Public: `{"available": true/false}` |
| GET | `/api/v1/admin/ai/status` | Admin only: each provider's model, ready/paused, used today |
| POST | `/api/v1/ai/jobs?fresh=false` | Starts a job (202): `{id, done, providers:[…PENDING], results:[]}` |
| GET | `/api/v1/ai/jobs/{id}` | Poll ~every second; `results` grow as providers answer |
| POST | `/api/v1/ai/suggestions` | One-shot: waits for all providers, returns every dish |

How it works (`sa.natbokh.api.ai`):

- `AiProvider` — one interface; `OpenAiCompatibleProvider` (Groq, Gemini, OpenRouter,
  Cerebras… anything with `/chat/completions`) and `OllamaClient`.
  JSON is forced with `response_format: json_schema`; models without it get JSON mode
  with the schema in the prompt.
- `ProviderSlot` — free-quota bookkeeping per provider (pause after 429, daily limit,
  max parallel requests; keep Ollama at 1).
- `AiSuggestionService` — starts all ready providers on virtual threads, merges results
  into an `AiJob` (duplicates across providers are dropped), caches finished jobs 60 min.
- `AiDishMapper` (unit-tested) maps names to our catalog (دجاج → فراخ), computes what's
  missing, links steps to ingredients, clamps numbers and drops broken dishes.

### Saved AI dishes and "trusted"

Every AI dish is saved in `ai_dish` (migration `V3__ai_dishes.sql`) as soon as a provider
answers; a dish with a name we already have is merged (one id for everyone).

- **Reuse:** saved dishes that fit the user's ingredients are shown first (labelled
  "محفوظة" / "مجرَّبة"). When there are enough, no AI is called at all.
- **Feedback:** at the end of the cook screen the app asks "الأكلة نجحت معاك؟" and sends
  `POST /api/v1/ai/dishes/{id}/feedback` `{deviceId, completed, seconds, liked}`.
  A completion counts only after `max(60 s, half the step timers)`; each device counts once.
- **Rules** (`AiTrustRules`, unit-tested): `PENDING → TRUSTED` after
  `AI_TRUST_COMPLETIONS` (default 1) real completions with 👍 ≥ 👎;
  `→ REJECTED` after `AI_REJECT_DISLIKES` (default 3) 👎 that outnumber 👍.
  TRUSTED dishes appear in `/api/v1/dishes` like your own dishes.
- **Admin:** `GET /api/v1/admin/ai-dishes?status=`, `PATCH …/{id}/status`, `DELETE …/{id}`.
  A status chosen by the admin is locked; `PENDING` hands it back to the rules.

Add another free provider by copying a block under `app.ai.providers` in
`application.yml` (an OpenRouter example is there, commented out).

Settings (env vars): `GROQ_API_KEY`, `GROQ_MODEL`, `GROQ_DAILY_LIMIT`, `GEMINI_API_KEY`,
`CLOUDFLARE_ACCOUNT_ID`, `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_MODEL`, `CEREBRAS_API_KEY`, `CEREBRAS_MODEL`,
`GEMINI_MODEL`, `GEMINI_DAILY_LIMIT`, `OLLAMA_ENABLED`, `OLLAMA_URL`, `OLLAMA_MODEL`,
`OLLAMA_TIMEOUT`, `AI_SUGGESTIONS` (dishes per provider, 5), `AI_MAX_TOKENS` (1400), `OLLAMA_MAX_TOKENS` (2500).

Free model IDs change: if a provider starts failing with 404, copy the current model id
from its console into the `*_MODEL` env var.

## Database

Flyway migrations in `src/main/resources/db/migration`:

- `V1__schema.sql` — `ingredient`, `ingredient_alias`, `dish`, `dish_mood`, `dish_meal`,
  `dish_ingredient`, `cook_step`, `cook_step_ingredient`
- `V2__seed.sql` — 21 ingredients, 8 dishes with steps
- `V3__ai_dishes.sql` — `ai_dish`, `ai_dish_feedback` (saved AI dishes and ratings)
- `V4__ingredient_categories.sql` — `ingredient.category` (6 Home screen groups) and 74 more ingredients with aliases
- `V6__ai_dish_cuisine.sql` — `ai_dish.cuisine`: AI dishes are saved and reused per cuisine
- `V5__cumin_selectable.sql` — كمون becomes a normal spice the user picks (staples are now زيت، ملح، مية)

To add a dish, add a new migration (`V3__more_dishes.sql`). Never edit a migration
that has already run.

## Configuration (env vars)

| Variable | Default |
|---|---|
| `DB_URL` | `jdbc:postgresql://localhost:5433/natbokh` |
| `DB_USER` / `DB_PASSWORD` | `natbokh` / `natbokh` |
| `PORT` | `8080` |
| `ADMIN_USERNAME` / `ADMIN_PASSWORD` | `admin` / `natbokh-admin` |
| `GROQ_API_KEY` / `GEMINI_API_KEY` | empty (provider off) |
| `OLLAMA_ENABLED` / `OLLAMA_URL` / `OLLAMA_MODEL` | `true` / `http://localhost:11434` / `qwen3:4b` |
| `CORS_ORIGINS` | `http://localhost:*,http://127.0.0.1:*` |
