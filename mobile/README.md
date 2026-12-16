# نطبخ إيه النهارده؟ (natbokh_eh)

Arabic-first (RTL) Flutter app: tell it what's in your kitchen, swipe through
dish suggestions, open the recipe, and cook step by step.

## First run

```bash
cd C:\personal\projects\natbokh\mobile

# 1) Generate the android/ and ios/ platform folders.
#    Existing files (lib/, pubspec.yaml, test/) are kept, not overwritten.
flutter create . --org sa.natbokh --project-name natbokh_eh --platforms android,ios

# 2) Get packages
flutter pub get

# 3) Run on an emulator or a connected phone
flutter run

# Optional: run the unit tests
flutter test
```

> `google_fonts` downloads the Readex Pro font at runtime. Debug builds work as-is.
> For **release** builds on Android add this line inside `<manifest>` in
> `android/app/src/main/AndroidManifest.xml`:
> `<uses-permission android:name="android.permission.INTERNET"/>`
> (or bundle the font files under `assets/` later).

## Structure

```
lib/
  main.dart                 App, Arabic locale, theme, router
  app/theme.dart            Colors + dark theme (from the canvas design)
  app/router.dart           /  ->  /suggestions  ->  /recipe/:id  ->  /cook/:id
  models/dish.dart          Dish, ingredients, steps, Mood, InputMode
  data/mock_data.dart       Sample recipes + ingredient synonyms
  state/kitchen_state.dart  Selected ingredients, mood, matching & ranking
  services/ingredient_recognizer.dart   Voice -> text -> ingredients
  features/
    home/    3 input modes (pick / voice / photo) + mood + CTA + ad slot
    swipe/   Swipeable cards, native-ad card every 3 dishes
    recipe/  Servings scaling, have/missing, share missing on WhatsApp
    cook/    Step-by-step with a real countdown timer (no ads here)
  widgets/   Shared buttons, plate illustration, AdMob banner placeholder
```

## Backend

The app loads ingredients and dishes from the backend (Spring Boot + PostgreSQL,
in `C:\personal\projects\natbokh\backend`). If the API isn't running it silently uses the
built-in offline copy in `lib/data/mock_data.dart`, so the app always works.

```powershell
# Chrome (default URL is http://localhost:8080)
flutter run -d chrome

# Android emulator: the PC is 10.0.2.2 from inside the emulator
flutter run --dart-define=API_URL=http://10.0.2.2:8080

# Real phone on the same Wi-Fi: use your PC's IP (ipconfig)
flutter run --dart-define=API_URL=http://192.168.1.20:8080
```

Android blocks plain `http://` by default. For local development add
`android:usesCleartextTraffic="true"` to the `<application>` tag in
`android/app/src/main/AndroidManifest.xml` (use HTTPS in production).

The debug console prints `Catalog: loaded N dishes from …` when the API answered,
or `Catalog: backend not reachable, using offline data` when it didn't.

## AI suggestions (اقتراحات ذكية)

The ✨ button on the swipe screen (and the link on Home when nothing matches) opens
`/ai`. It starts a job with `POST /api/v1/ai/jobs` and polls `GET /api/v1/ai/jobs/{id}`
every 1.2 s. The backend asks Groq, Gemini and Ollama in parallel, so the fastest
provider's dishes appear first and the others are added below as they arrive (each card
shows which AI wrote it). AI dishes open in the same recipe and cook screens. If no
provider is available, the screen shows the backend's message and a retry button.

After the last cooking step of an AI dish the app asks "الأكلة نجحت معاك؟" (👍 / 👎 /
skip) and sends it with an anonymous device id (`lib/services/device_id.dart`,
stored with `shared_preferences`). Dishes enough people cooked and liked become
"trusted" and show up in the normal suggestions. Run `flutter pub get` after pulling.

## Theme

- Dark by default; tap the sun/moon button in the home header for light. The choice is remembered.
- All theme colors live in `Palette` (`lib/app/theme.dart`), read with `context.palette`.
- Dish photos: `cardImage` (top-down, transparent PNG) and `heroImage` (wide) on each `Dish`.
  Dishes without photos fall back to the drawn plate.
- Ad slots are hidden by default; set `kShowAdPlaceholders = true` in
  `lib/widgets/ad_banner_slot.dart` to see where banners go.

## What works now

- Picking ingredients, search, moods
- Ranking: dishes missing ≤ 2 ingredients, chosen mood first, then fewest missing, then fastest
- Voice mode with a mock recognizer + a real Arabic text parser (synonyms like دجاج → فراخ)
- Swipe right = next dish, left = previous, tap the card = pick it
- Recipe quantities scale with servings; missing items highlighted; WhatsApp share
- Cook mode with progress bar and a working timer

## Next steps

1. **Voice (free, on-device):** `flutter pub add speech_to_text`, implement
   `IngredientRecognizer` with localeId `ar-SA` / `ar-EG`, add mic permissions.
2. **Ads:** `flutter pub add google_mobile_ads`, replace `AdBannerSlot` and the
   sponsored card with real `BannerAd` / `NativeAd` (use test unit IDs first).
3. **Photo:** `flutter pub add image_picker`, compress, send to the Spring Boot
   endpoint that calls the vision model.
4. **Backend:** move `kDishes` to Spring Boot + PostgreSQL (`GET /dishes`).
5. Keep the screen awake in cook mode: `wakelock_plus`.
