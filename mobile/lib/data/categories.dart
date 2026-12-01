import 'package:flutter/material.dart';

/// The ingredient groups on the Home screen ("أقسام المكونات").
/// The backend sends each ingredient's group (`category`); the map at the
/// bottom is only the offline fallback.
/// In the order shown on Home: بروتين، نشويات، بقوليات، فاكهة وخضار، ألبان وجبن، توابل وصلصات.
enum IngredientCategory { protein, starches, legumes, vegetables, dairy, spices }

extension IngredientCategoryInfo on IngredientCategory {
  /// Short name for the tile.
  String get label => switch (this) {
        IngredientCategory.vegetables => 'فاكهة وخضار',
        IngredientCategory.protein => 'بروتين',
        IngredientCategory.dairy => 'ألبان وجبن',
        IngredientCategory.starches => 'نشويات',
        IngredientCategory.legumes => 'بقوليات',
        IngredientCategory.spices => 'توابل وصلصات',
      };

  /// Full name for the sheet title.
  String get title => switch (this) {
        IngredientCategory.vegetables => 'فواكه وخضروات',
        IngredientCategory.protein => 'بروتينات',
        IngredientCategory.dairy => 'ألبان وأجبان',
        IngredientCategory.starches => 'نشويات ومخبوزات',
        IngredientCategory.legumes => 'بقوليات',
        IngredientCategory.spices => 'توابل وصلصات',
      };

  /// Same codes as the backend (ingredient.category).
  String get code => name.toUpperCase();

  /// Picture for the tile, or null to show [emojis] instead.
  String? get image => switch (this) {
        IngredientCategory.vegetables => 'assets/images/cat_veg.png',
        IngredientCategory.protein => 'assets/images/cat_protein.png',
        IngredientCategory.starches => 'assets/images/cat_starch.png',
        IngredientCategory.spices => 'assets/images/cat_staples.png',
        IngredientCategory.dairy || IngredientCategory.legumes => null,
      };

  String get emojis => switch (this) {
        IngredientCategory.dairy => '🧀🥛',
        IngredientCategory.legumes => '🫘🥣',
        IngredientCategory.vegetables => '🍅🥒',
        IngredientCategory.protein => '🍗🥩',
        IngredientCategory.starches => '🍚🍞',
        IngredientCategory.spices => '🧂🌶️',
      };

  IconData get icon => switch (this) {
        IngredientCategory.vegetables => Icons.eco_rounded,
        IngredientCategory.protein => Icons.kebab_dining_outlined,
        IngredientCategory.dairy => Icons.water_drop_rounded,
        IngredientCategory.starches => Icons.grass_rounded,
        IngredientCategory.legumes => Icons.grain_rounded,
        IngredientCategory.spices => Icons.star_rounded,
      };

  Color get iconColor => switch (this) {
        IngredientCategory.vegetables => const Color(0xFF4E9A2F),
        IngredientCategory.protein => const Color(0xFFE0703F),
        IngredientCategory.dairy => const Color(0xFF5B9BD5),
        IngredientCategory.starches => const Color(0xFFD9A23A),
        IngredientCategory.legumes => const Color(0xFF9C6B3C),
        IngredientCategory.spices => const Color(0xFFF2A93B),
      };

  /// Tile background (light mode).
  Color get tint => switch (this) {
        IngredientCategory.vegetables => const Color(0xFFF6EEDC),
        IngredientCategory.protein => const Color(0xFFFBE4DA),
        IngredientCategory.dairy => const Color(0xFFF1F0EA),
        IngredientCategory.starches => const Color(0xFFF8EBD7),
        IngredientCategory.legumes => const Color(0xFFF3E6D6),
        IngredientCategory.spices => const Color(0xFFFBE9D2),
      };
}

IngredientCategory? categoryFromCode(String? code) {
  for (final c in IngredientCategory.values) {
    if (c.code == code) return c;
  }
  return null;
}

/// Offline fallback: which group each built-in ingredient belongs to.
const kIngredientGroups = <String, IngredientCategory>{
  'فراخ': IngredientCategory.protein,
  'لحمة': IngredientCategory.protein,
  'بيض': IngredientCategory.protein,
  'جبنة': IngredientCategory.dairy,
  'زبادي': IngredientCategory.dairy,
  'عدس': IngredientCategory.legumes,
  'فول': IngredientCategory.legumes,
  'رز': IngredientCategory.starches,
  'مكرونة': IngredientCategory.starches,
  'طماطم': IngredientCategory.vegetables,
  'بطاطس': IngredientCategory.vegetables,
  'بصل': IngredientCategory.vegetables,
  'كوسة': IngredientCategory.vegetables,
  'فلفل رومي': IngredientCategory.vegetables,
  'جزر': IngredientCategory.vegetables,
  'ليمون': IngredientCategory.vegetables,
  'بهارات كبسة': IngredientCategory.spices,
  'كمون': IngredientCategory.spices,
  'خيار': IngredientCategory.vegetables,
  'ثوم': IngredientCategory.vegetables,
  'باذنجان': IngredientCategory.vegetables,
  'فلفل حار': IngredientCategory.vegetables,
  'فلفل ألوان': IngredientCategory.vegetables,
  'سبانخ': IngredientCategory.vegetables,
  'ملوخية': IngredientCategory.vegetables,
  'بسلة': IngredientCategory.vegetables,
  'فاصوليا خضراء': IngredientCategory.vegetables,
  'قرنبيط': IngredientCategory.vegetables,
  'بروكلي': IngredientCategory.vegetables,
  'مشروم': IngredientCategory.vegetables,
  'خس': IngredientCategory.vegetables,
  'بامية': IngredientCategory.vegetables,
  'ذرة': IngredientCategory.vegetables,
  'بقدونس': IngredientCategory.vegetables,
  'كزبرة خضراء': IngredientCategory.vegetables,
  'شبت': IngredientCategory.vegetables,
  'سمك': IngredientCategory.protein,
  'جمبري': IngredientCategory.protein,
  'تونة': IngredientCategory.protein,
  'كبدة': IngredientCategory.protein,
  'سجق': IngredientCategory.protein,
  'لانشون': IngredientCategory.protein,
  'هوت دوج': IngredientCategory.protein,
  'صدور دجاج': IngredientCategory.protein,
  'أوراك دجاج': IngredientCategory.protein,
  'لحم مفروم': IngredientCategory.protein,
  'لحم مكعبات': IngredientCategory.protein,
  'لبن': IngredientCategory.dairy,
  'زبدة': IngredientCategory.dairy,
  'قشطة': IngredientCategory.dairy,
  'كريمة طبخ': IngredientCategory.dairy,
  'جبنة موتزاريلا': IngredientCategory.dairy,
  'جبنة شيدر': IngredientCategory.dairy,
  'جبنة رومي': IngredientCategory.dairy,
  'جبنة فيتا': IngredientCategory.dairy,
  'جبنة كريمي': IngredientCategory.dairy,
  'لبنة': IngredientCategory.dairy,
  'عيش بلدي': IngredientCategory.starches,
  'توست': IngredientCategory.starches,
  'عيش شامي': IngredientCategory.starches,
  'تورتيلا': IngredientCategory.starches,
  'شعيرية': IngredientCategory.starches,
  'برغل': IngredientCategory.starches,
  'فريك': IngredientCategory.starches,
  'شوفان': IngredientCategory.starches,
  'دقيق': IngredientCategory.starches,
  'بقسماط': IngredientCategory.starches,
  'حمص': IngredientCategory.legumes,
  'فول صويا': IngredientCategory.legumes,
  'فاصوليا بيضاء': IngredientCategory.legumes,
  'لوبيا': IngredientCategory.legumes,
  'ترمس': IngredientCategory.legumes,
  'فلفل أسود': IngredientCategory.spices,
  'كركم': IngredientCategory.spices,
  'بابريكا': IngredientCategory.spices,
  'كزبرة ناشفة': IngredientCategory.spices,
  'قرفة': IngredientCategory.spices,
  'زنجبيل': IngredientCategory.spices,
  'شطة': IngredientCategory.spices,
  'كاري': IngredientCategory.spices,
  'سماق': IngredientCategory.spices,
  'زعتر': IngredientCategory.spices,
  'ورق لورا': IngredientCategory.spices,
  'حبهان': IngredientCategory.spices,
  'قرنفل': IngredientCategory.spices,
  'صلصة طماطم': IngredientCategory.spices,
  'خل': IngredientCategory.spices,
  'صويا صوص': IngredientCategory.spices,
  'طحينة': IngredientCategory.spices,
  'مايونيز': IngredientCategory.spices,
  'كاتشب': IngredientCategory.spices,
  'مستردة': IngredientCategory.spices,
};
