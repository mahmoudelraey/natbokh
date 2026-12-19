import 'package:flutter/material.dart';

enum InputMode { pick, voice, photo }

enum Mood { fast, light, family, healthy }

enum Meal { breakfast, lunch, dinner, appetizer, dessert }

extension MoodLabel on Mood {
  String get label => switch (this) {
        Mood.fast => 'سريع',
        Mood.light => 'خفيف',
        Mood.family => 'للعيلة',
        Mood.healthy => 'صحي',
      };

  IconData get icon => switch (this) {
        Mood.fast => Icons.schedule_rounded,
        Mood.light => Icons.eco_outlined,
        Mood.family => Icons.groups_outlined,
        Mood.healthy => Icons.monitor_heart_outlined,
      };
}

extension MealLabel on Meal {
  /// Breakfast, lunch or dinner: a full menu can be suggested for it.
  bool get isMainMeal => this != Meal.appetizer && this != Meal.dessert;

  String get label => switch (this) {
        Meal.breakfast => 'فطار',
        Meal.lunch => 'غدا',
        Meal.dinner => 'عشا',
        Meal.appetizer => 'مقبلات',
        Meal.dessert => 'حلو',
      };

  IconData get icon => switch (this) {
        Meal.breakfast => Icons.wb_twilight_rounded,
        Meal.lunch => Icons.wb_sunny_outlined,
        Meal.dinner => Icons.nightlight_outlined,
        Meal.appetizer => Icons.tapas_outlined,
        Meal.dessert => Icons.cake_outlined,
      };

  /// Home title, e.g. "نتعشى إيه النهارده؟"
  String get question => switch (this) {
        Meal.breakfast => 'نفطر إيه النهارده؟',
        Meal.lunch => 'نتغدى إيه النهارده؟',
        Meal.dinner => 'نتعشى إيه النهارده؟',
        Meal.appetizer => 'نفتح نفسنا بإيه النهارده؟',
        Meal.dessert => 'نحلّي بإيه النهارده؟',
      };

  /// Swipe screen title, e.g. "اختار عشاك"
  String get pickTitle => switch (this) {
        Meal.breakfast => 'اختار فطارك',
        Meal.lunch => 'اختار غداك',
        Meal.dinner => 'اختار عشاك',
        Meal.appetizer => 'اختار المقبلات',
        Meal.dessert => 'اختار الحلو',
      };

  /// Sensible default from the time of day.
  static Meal forNow([DateTime? now]) {
    final hour = (now ?? DateTime.now()).hour;
    if (hour >= 4 && hour < 11) return Meal.breakfast;
    if (hour >= 11 && hour < 17) return Meal.lunch;
    return Meal.dinner;
  }
}

/// Parses "FAST" / "BREAKFAST" from the API into the matching enum value.
T? _enumFromApi<T extends Enum>(List<T> values, Object? raw) {
  final name = raw?.toString().toLowerCase();
  for (final v in values) {
    if (v.name == name) return v;
  }
  return null;
}

/// "#FF7A59" -> Color(0xFFFF7A59)
Color _hexColor(Object? raw, Color fallback) {
  final hex = raw?.toString().replaceFirst('#', '') ?? '';
  final value = int.tryParse(hex.length == 6 ? 'FF$hex' : hex, radix: 16);
  return value == null ? fallback : Color(value);
}

class RecipeIngredient {
  const RecipeIngredient(this.name, this.qty, this.unit);

  final String name;
  final double qty;
  final String unit;

  factory RecipeIngredient.fromJson(Map<String, dynamic> j) => RecipeIngredient(
        j['name'] as String,
        (j['qty'] as num).toDouble(),
        j['unit'] as String,
      );

  Map<String, dynamic> toJson() => {'name': name, 'qty': qty, 'unit': unit};
}

class CookStep {
  const CookStep(this.text, {this.seconds = 0, this.uses = const []});

  final String text;

  /// Timer for this step in seconds (0 = no timer).
  final int seconds;

  /// Ingredients used in this step (shown as chips in cook mode).
  final List<String> uses;

  factory CookStep.fromJson(Map<String, dynamic> j) => CookStep(
        j['text'] as String,
        seconds: (j['seconds'] as num?)?.toInt() ?? 0,
        uses: [for (final u in (j['uses'] as List? ?? const [])) u as String],
      );

  Map<String, dynamic> toJson() => {'text': text, 'seconds': seconds, 'uses': uses};
}

/// An ingredient as the API describes it (chips + staples).
class IngredientInfo {
  const IngredientInfo({
    required this.name,
    this.emoji,
    this.staple = false,
    this.selectable = true,
    this.aliases = const [],
    this.category,
    this.image,
  });

  final String name;
  final String? emoji;

  /// Real photo uploaded from the admin ("/api/v1/images/…"), shown instead of [emoji].
  final String? image;
  final bool staple;
  final bool selectable;
  final List<String> aliases;

  /// Home screen group code: VEGETABLES, PROTEIN, DAIRY, STARCHES, LEGUMES, SPICES.
  final String? category;

  factory IngredientInfo.fromJson(Map<String, dynamic> j) => IngredientInfo(
        name: j['name'] as String,
        emoji: j['emoji'] as String?,
        staple: j['staple'] as bool? ?? false,
        selectable: j['selectable'] as bool? ?? true,
        aliases: [for (final a in (j['aliases'] as List? ?? const [])) a as String],
        category: j['category'] as String?,
        image: j['image'] as String?,
      );
}

class Dish {
  const Dish({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.minutes,
    required this.level,
    required this.ingredients,
    required this.steps,
    required this.moods,
    required this.meals,
    required this.cardColor,
    required this.baseColor,
    required this.toppingColor,
    this.baseServings = 4,
    this.cardImage,
    this.heroImage,
    this.imageCredit,
    this.aliases = const [],
  });

  final String id;
  final String name;
  final String subtitle;
  final int minutes;
  final String level;
  final int baseServings;
  final List<RecipeIngredient> ingredients;
  final List<CookStep> steps;
  final Set<Mood> moods;
  final Set<Meal> meals;

  /// Card background on the swipe screen.
  final Color cardColor;

  /// Used by the drawn plate when a dish has no photo yet.
  final Color baseColor;
  final Color toppingColor;

  /// Top-down photo with a transparent background (swipe card).
  final String? cardImage;

  /// Wide photo for the recipe header.
  final String? heroImage;

  /// Who took the photo when it isn't ours (AI dishes: a Pixabay photographer).
  final ImageCredit? imageCredit;

  /// Other names people use for it (طعمية: فلافل); search finds the dish by them too.
  final List<String> aliases;

  factory Dish.fromJson(Map<String, dynamic> j) => Dish(
        id: j['id'] as String,
        name: j['name'] as String,
        subtitle: j['subtitle'] as String? ?? '',
        minutes: (j['minutes'] as num).toInt(),
        level: j['level'] as String? ?? '',
        baseServings: (j['baseServings'] as num?)?.toInt() ?? 4,
        moods: {
          for (final m in (j['moods'] as List? ?? const []))
            if (_enumFromApi(Mood.values, m) case final mood?) mood,
        },
        meals: {
          for (final m in (j['meals'] as List? ?? const []))
            if (_enumFromApi(Meal.values, m) case final meal?) meal,
        },
        cardColor: _hexColor(j['cardColor'], const Color(0xFFFF7A59)),
        baseColor: _hexColor(j['baseColor'], const Color(0xFFF4D9A6)),
        toppingColor: _hexColor(j['toppingColor'], const Color(0xFFB5652B)),
        cardImage: j['cardImage'] as String?,
        heroImage: j['heroImage'] as String?,
        imageCredit: ImageCredit.fromJson(j['imageCredit']),
        aliases: [
          for (final a in (j['aliases'] as List? ?? const []))
            if (a is String && a.trim().isNotEmpty) a,
        ],
        ingredients: [
          for (final i in (j['ingredients'] as List? ?? const []))
            RecipeIngredient.fromJson(i as Map<String, dynamic>),
        ],
        steps: [
          for (final s in (j['steps'] as List? ?? const []))
            CookStep.fromJson(s as Map<String, dynamic>),
        ],
      );

  /// Same shape as the API (used to save an AI dish in "أكلاتي").
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'subtitle': subtitle,
        'minutes': minutes,
        'level': level,
        'baseServings': baseServings,
        'moods': [for (final m in moods) m.name.toUpperCase()],
        'meals': [for (final m in meals) m.name.toUpperCase()],
        'cardColor': _hex(cardColor),
        'baseColor': _hex(baseColor),
        'toppingColor': _hex(toppingColor),
        'cardImage': cardImage,
        'heroImage': heroImage,
        if (imageCredit != null) 'imageCredit': imageCredit!.toJson(),
        if (aliases.isNotEmpty) 'aliases': aliases,
        'ingredients': [for (final i in ingredients) i.toJson()],
        'steps': [for (final s in steps) s.toJson()],
        'active': true,
      };
}

/// Color(0xFFFF7A59) -> "#FF7A59"
String _hex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// "📷 {name} · {source}" under the recipe photo, opening [url].
class ImageCredit {
  const ImageCredit({required this.name, required this.source, this.url});

  final String name;
  final String source;
  final String? url;

  static ImageCredit? fromJson(Object? j) {
    if (j is! Map) return null;
    final name = (j['name'] as String?)?.trim() ?? '';
    if (name.isEmpty) return null;
    final url = j['url'] as String?;
    return ImageCredit(
      name: name,
      source: (j['source'] as String?)?.trim().isNotEmpty == true ? j['source'] as String : 'Pixabay',
      // Only https links to the photo's page are opened.
      url: url != null && url.startsWith('https://') ? url : null,
    );
  }

  Map<String, dynamic> toJson() => {'name': name, 'source': source, 'url': url};
}
