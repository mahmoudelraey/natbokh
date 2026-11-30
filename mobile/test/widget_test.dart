import 'package:flutter_test/flutter_test.dart';
import 'package:natbokh_eh/data/catalog.dart';
import 'package:natbokh_eh/data/categories.dart';
import 'package:natbokh_eh/data/mock_data.dart';
import 'package:natbokh_eh/models/dish.dart';
import 'package:natbokh_eh/services/api_client.dart';
import 'package:natbokh_eh/state/ai_state.dart';
import 'package:natbokh_eh/services/ingredient_recognizer.dart';
import 'package:natbokh_eh/state/kitchen_state.dart';
import 'package:natbokh_eh/utils/arabic.dart';

void main() {
  test('Arabic digits', () {
    expect(arNum(45), '٤٥');
    expect(arQty(1.5), '١٫٥');
    expect(arClock(125), '٠٢:٠٥');
  });

  test('Speech text -> ingredients (with synonyms)', () {
    final found = parseIngredients('عندي دجاج وأرز وطماطم');
    expect(found, containsAll(<String>['فراخ', 'رز', 'طماطم']));
  });

  test('Staples are never missing', () {
    final kabsa = dishById('kabsa')!;
    final match = matchDish(kabsa, {'فراخ', 'رز', 'بصل', 'طماطم'}, kStaples);
    expect(match.missing, ['بهارات كبسة']);
    // Basics the user didn't pick are listed as "check you have" instead.
    expect(match.assumed, isNotEmpty);
    expect(match.assumed.every(kStaples.contains), isTrue);
    expect(match.percent, greaterThanOrEqualTo(80));
  });

  test('Meal from time of day', () {
    expect(MealLabel.forNow(DateTime(2026, 1, 1, 8)), Meal.breakfast);
    expect(MealLabel.forNow(DateTime(2026, 1, 1, 14)), Meal.lunch);
    expect(MealLabel.forNow(DateTime(2026, 1, 1, 21)), Meal.dinner);
  });

  test('Dish JSON from the backend', () {
    final dish = Dish.fromJson({
      'id': 'ful',
      'name': 'فول مدمس',
      'subtitle': 'فطار مصري أصيل',
      'minutes': 10,
      'level': 'سهلة جدًا',
      'baseServings': 2,
      'moods': ['FAST', 'HEALTHY'],
      'meals': ['BREAKFAST', 'DINNER'],
      'cardColor': '#FFC46B',
      'baseColor': '#8B5A2B',
      'toppingColor': '#E8C07A',
      'cardImage': null,
      'heroImage': null,
      'ingredients': [
        {'name': 'فول', 'qty': 1.0, 'unit': 'علبة'},
      ],
      'steps': [
        {'text': 'سخّن الفول', 'seconds': 300, 'uses': ['فول', 'مية']},
      ],
    });
    expect(dish.meals, {Meal.breakfast, Meal.dinner});
    expect(dish.moods, {Mood.fast, Mood.healthy});
    expect(dish.cardColor.toARGB32(), 0xFFFFC46B);
    expect(dish.steps.single.uses, ['فول', 'مية']);
  });

  test('Catalog from API keeps chips, staples and aliases', () {
    final catalog = Catalog.fromApi([
      const IngredientInfo(name: 'فراخ', emoji: '🍗', aliases: ['دجاج']),
      const IngredientInfo(name: 'زيت', staple: true, selectable: false),
    ], const []);
    expect(catalog.chips, ['فراخ']);
    expect(catalog.staples, {'زيت'});
    expect(catalog.synonyms['دجاج'], 'فراخ');
  });

  test('AI suggestion JSON from the backend', () {
    final s = AiSuggestion.fromJson({
      'dish': {
        'id': 'ai-x1-1',
        'name': 'مقلوبة دجاج',
        'subtitle': 'طبق شامي',
        'minutes': 50,
        'level': 'متوسطة',
        'baseServings': 4,
        'moods': ['FAMILY'],
        'meals': ['LUNCH'],
        'cardColor': '#FF7A59',
        'baseColor': '#F4D9A6',
        'toppingColor': '#B5652B',
        'cardImage': null,
        'heroImage': null,
        'ingredients': [
          {'name': 'فراخ', 'qty': 1.0, 'unit': 'كيلو'},
          {'name': 'باذنجان', 'qty': 2.0, 'unit': 'حبة'},
        ],
        'steps': [
          {'text': 'حمّر الفراخ', 'seconds': 510, 'uses': ['فراخ']},
        ],
        'active': true,
      },
      'missing': ['باذنجان'],
      'percent': 50,
    });
    expect(s.dish.name, 'مقلوبة دجاج');
    expect(s.missing, ['باذنجان']);
    expect(isAiDish(s.dish.id), isTrue);
    expect(DishMatch(s.dish, s.missing).percent, 50);
  });

  test('AI job snapshot: partial results, no provider names', () {
    final snap = AiJobSnapshot.fromJson({
      'id': 'j1',
      'done': false,
      'pending': 1,
      'results': [
        {
          'source': 'trusted',
          'suggestion': {
            'dish': {
              'id': 'ai-k1p0-1',
              'name': 'كبسة فراخ',
              'subtitle': 'رز بالبهارات',
              'minutes': 60,
              'level': 'سهلة',
              'baseServings': 4,
              'moods': ['FAMILY'],
              'meals': ['LUNCH'],
              'cardColor': '#C8FF4D',
              'baseColor': '#F4D9A6',
              'toppingColor': '#B5652B',
              'ingredients': [
                {'name': 'فراخ', 'qty': 1.0, 'unit': 'كيلو'},
              ],
              'steps': [
                {'text': 'اطبخ الفراخ', 'seconds': 1200, 'uses': ['فراخ']},
              ],
              'active': true,
            },
            'missing': [],
            'percent': 100,
          },
        },
      ],
    });
    expect(snap.done, isFalse);
    expect(snap.pending, 1);
    expect(snap.error, isNull);
    expect(snap.results.single.tag, 'مجرَّبة');
    expect(snap.results.single.suggestion.dish.name, 'كبسة فراخ');
    expect(AiJobItem('ai', snap.results.single.suggestion).tag, isNull);
  });

  test('Ingredient groups come from the backend, with an offline fallback', () {
    final catalog = Catalog.fromApi([
      const IngredientInfo(name: 'جمبري', emoji: '🦐', category: 'PROTEIN'),
      const IngredientInfo(name: 'كركم', category: 'SPICES'),
      const IngredientInfo(name: 'طماطم'), // old backend: no category
      const IngredientInfo(name: 'زيت', staple: true, selectable: false),
    ], const []);
    expect(catalog.groupOf('جمبري'), IngredientCategory.protein);
    expect(catalog.groupOf('كركم'), IngredientCategory.spices);
    expect(catalog.groupOf('طماطم'), IngredientCategory.vegetables);
    expect(catalog.groupOf('زيت'), isNull);
    expect(categoryFromCode('DAIRY'), IngredientCategory.dairy);
  });

  test('Search ignores Arabic spelling differences', () {
    expect(arMatches('جبنة', 'جبنه'), isTrue);
    expect(arMatches('جبنة موتزاريلا', 'جبنه'), isTrue);
    expect(arMatches('أرز', 'ارز'), isTrue);
    expect(arMatches('جبنة', 'الجبنة'), isTrue);
    expect(arMatches('ذرة', 'ذُرة'), isTrue);
    expect(arMatches('لحم مفروم', '  لحم   مفروم '), isTrue);
    expect(arMatches('طماطم', 'بطاطس'), isFalse);
    expect(parseIngredients('عندي جبنه ومكرونه', {'جبنة': 'جبنة', 'مكرونة': 'مكرونة'}),
        {'جبنة', 'مكرونة'});
  });

  test('Dish using most of the picked ingredients comes first', () {
    Dish dish(String id, List<String> ingredients) => Dish.fromJson({
          'id': id,
          'name': id,
          'subtitle': '',
          'minutes': 30,
          'level': 'سهلة',
          'moods': ['FAMILY'],
          'meals': ['LUNCH'],
          'cardColor': '#FFC46B',
          'baseColor': '#8B5A2B',
          'toppingColor': '#E8C07A',
          'ingredients': [
            for (final i in ingredients) {'name': i, 'qty': 1.0, 'unit': 'كوباية'},
          ],
          'steps': const [],
        });

    final have = {'مكرونة', 'عدس', 'فلفل اسود', 'طماطم'};
    const staples = {'زيت', 'ملح', 'مية'};
    bool isSpice(String n) => n == 'فلفل اسود';

    final koshari = coverageOf(
        dish('koshari', ['مكرونة', 'عدس', 'رز', 'طماطم', 'بصل', 'زيت']), have, staples, isSpice);
    final pasta = coverageOf(
        dish('pasta', ['مكرونة', 'طماطم', 'ثوم', 'زيت', 'فلفل اسود']), have, staples, isSpice);
    final fries = coverageOf(dish('fries', ['بطاطس', 'زيت', 'ملح']), have, staples, isSpice);
    final mashed = coverageOf(
        dish('mashed', ['بطاطس', 'بصل', 'زيت', 'فلفل اسود']), have, staples, isSpice);

    final required = requiredMain(have, staples, isSpice, 1);
    expect(koshari.score, greaterThan(pasta.score));
    expect(isRelevant(fries, required), isFalse);
    expect(isRelevant(mashed, required), isFalse); // only shares a spice
    expect(isRelevant(koshari, required), isTrue);
  });
}
