import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_check/core/services/food_lookup_service.dart';
import 'package:nutri_check/core/services/groq.dart';
import 'package:nutri_check/core/services/meal_photo_service.dart';
import 'package:nutri_check/data/models/user_model.dart';
import 'package:nutri_check/domain/entities/food.dart';
import 'package:nutri_check/domain/entities/meal_entry.dart';
import 'package:nutri_check/domain/usecases/current_streak.dart';
import 'package:nutri_check/domain/usecases/log_meal.dart';
import 'package:openfoodfacts/openfoodfacts.dart';

import '../../support/fakes.dart';

void main() {
  test('a food survives being logged and read back', () {
    final meal = poha.toMeal(id: '1', type: MealType.breakfast, servings: 2.5);
    expect(meal.calories, 775);
    final back = Food.fromMeal(meal);
    expect(back.calories, 310);
    expect(back.grams, 220);
    expect(Food.fromJson(biscuits.toJson()).nutriScore, 'E');
  });

  test('the same food in the same meal grows one row', () {
    final a = poha.toMeal(id: '1', type: MealType.breakfast);
    final b = Food.fromJson({...poha.toJson(), 'name': ' poha '});
    var meals = logMeal([a], b.toMeal(id: '2', type: MealType.breakfast));
    expect(meals.single.servings, 2);
    expect(meals.single.calories, 620);
    meals = logMeal(meals, b.toMeal(id: '3', type: MealType.dinner));
    expect(meals.length, 2);
  });

  test('best streak is the longest run', () {
    expect(
      bestStreak([
        for (final n in [1, 2, 3, 7, 8]) daysAgo(n),
      ]),
      3,
    );
    expect(bestStreak(const []), 0);
  });

  test('a product becomes one serving, sodium in milligrams', () {
    final n = Nutriments.empty()
      ..setValue(Nutrient.energyKCal, PerSize.oneHundredGrams, 450)
      ..setValue(Nutrient.sodium, PerSize.oneHundredGrams, .3);
    final food = FoodLookupService.fromProduct(
      Product(
        productName: 'Glucose biscuits',
        brands: 'Acme',
        nutriments: n,
        servingQuantity: 28,
      ),
    )!;
    expect(food.name, 'Glucose biscuits, Acme');
    expect(food.calories, closeTo(126, .01));
    expect(food.sodium, closeTo(84, .01));
    expect(food.grams, closeTo(28, .01));
    expect(food.category, 'Sweets');
    expect(FoodLookupService.fromProduct(Product(productName: 'x')), null);
    expect(FoodLookupService.categoryOf('Coconut oil'), null);
  });

  test('a retired photo model is replaced by one that reads images', () {
    const list =
        '{"data":[{"id":"old","input_modalities":["image"],'
        '"output_modalities":["text"]},{"id":"words",'
        '"input_modalities":["text"],"output_modalities":["text"]},{"id":"new",'
        '"input_modalities":["text","image"],"output_modalities":["text"]}]}';
    expect(Groq.pickImageModel(list, 'old'), 'new');
    expect(Groq.pickImageModel('{"data":[]}', 'old'), null);
  });

  test('the bio is read back', () {
    expect(UserModel.fromMap({'bio': 'Hi'}).toDomain().bio, 'Hi');
  });

  test('photo answers are read even with text around them', () {
    final r = MealPhotoService.parse(
      'Here you go: ```json\n{"is_food":true,"meal_name":"Chole",'
      '"estimated_grams":"330","confidence":"HIGH","calories":520}\n```',
    );
    expect(r.food.name, 'Chole');
    expect(r.food.grams, 330);
    expect(r.confidence, 'high');
    expect(
      () => MealPhotoService.parse('{"is_food":false,"meal_name":"A shoe"}'),
      throwsA(isA<MealPhotoException>()),
    );
  });

  test('reads a food search result', () {
    final food = FoodLookupService.fromHit({
      'code': '8901058017687',
      'product_name': 'Masala noodles',
      'brands': ['xx:Maggi', 'xx:nestle'],
      'categories': ['en:noodles'],
      'nutriments': {'energy-kcal_100g': 384.0, 'proteins_100g': 8.2},
      'serving_quantity': 70.0,
      'nutriscore_grade': 'unknown',
      'nova_group': 4,
      'image_front_url': 'https://example.com/front.jpg',
      'images': {
        'selected': {
          'front': {
            'en': {'rev': 5},
            'hi': {'imgid': 3},
          },
        },
      },
    })!;
    expect(food.imageUrl, endsWith('/data/890/105/801/7687/3.400.jpg'));
    expect(food.name, 'Masala noodles, Maggi');
    expect(food.calories, closeTo(268.8, .01));
    expect(food.category, 'Grains');
    expect(FoodLookupService.fromHit({'product_name': 'x'}), null);
  });

  test('search words carry no symbols', () {
    expect(
      FoodLookupService.searchWords(' Parle-G "50:50" (OR) '),
      'parle g 50 50 or',
    );
    expect(FoodLookupService.searchWords('पोहा'), 'पोहा');
    expect(FoodLookupService.searchWords('***'), '');
  });
}
