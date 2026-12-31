import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:nutri_check/domain/entities/meal_entry.dart';

import 'support/fakes.dart';

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 60));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(fakeStorage);
  setUp(() => GetStorage().erase());
  tearDown(Get.reset);

  test('quick taps all count and are all saved', () async {
    final w = startWorld();
    await settle();
    for (var i = 0; i < 5; i++) {
      w.log.changeWater(1);
    }
    expect(w.log.day.value.waterIntake, 5);
    w.log
      ..addFood(poha, MealType.breakfast)
      ..addFood(poha, MealType.breakfast);
    await settle();
    final saved = w.nutrition.days[daysAgo(0)]!;
    expect(saved.waterIntake, 5);
    expect(saved.meals.single.servings, 2);
    expect(w.log.day.value, saved);
  });

  test('a change that cannot be saved is taken back', () async {
    final w = startWorld(
      before: (w) => w.nutrition.put(daysAgo(0), [
        rajma.toMeal(id: 'r', type: MealType.lunch),
      ]),
    );
    await settle();
    w.nutrition.fail = true;
    w.log.deleteMeal(w.log.meals.single);
    expect(w.log.meals, isEmpty);
    await settle();
    expect(w.log.meals.single.name, 'Rajma chawal');
  });

  test('copying yesterday merges with what is there', () async {
    final w = startWorld(
      before: (w) => w.nutrition
        ..put(daysAgo(1), [poha.toMeal(id: 'p', type: MealType.breakfast)])
        ..put(daysAgo(0), [poha.toMeal(id: 'q', type: MealType.breakfast)]),
    );
    await settle();
    await w.log.copyPreviousDay();
    await settle();
    expect(w.log.meals.single.servings, 2);
  });

  test('recent foods are listed once, newest first', () async {
    final w = startWorld(
      before: (w) => w.nutrition
        ..put(daysAgo(2), [poha.toMeal(id: 'p', type: MealType.breakfast)])
        ..put(daysAgo(1), [
          poha.toMeal(id: 'q', type: MealType.dinner),
          rajma.toMeal(id: 'r', type: MealType.dinner),
        ]),
    );
    await settle();
    expect(w.log.recentFoods, [rajma, poha]);
  });

  test('scans and favourites from 1.x are kept', () async {
    await GetStorage().write('recent_products_v3', [
      {
        'productName': 'Dahi',
        'barcode': '123',
        'nutrition': {'energy-kcal': 62, 'proteins': 4, 'sodium': .045},
      },
    ]);
    await GetStorage().write('favorite_meals_v1', [
      '{"name":"Poha","calories":310,"proteins":8}',
      'broken',
    ]);
    final w = startWorld();
    await settle();
    expect(w.log.scanned.single.sodium, 45);
    expect(w.log.favourites.single.calories, 310);
  });

  test('signing out empties the log, signing in fills it', () async {
    final w = startWorld(
      signedIn: false,
      before: (w) => w.nutrition.put(daysAgo(0), [
        poha.toMeal(id: 'p', type: MealType.breakfast),
      ]),
    );
    await settle();
    expect(w.log.meals, isEmpty);
    w.auth.userRx.value = FakeUser('u1');
    await settle();
    expect(w.log.meals.length, 1);
    expect(w.log.calorieGoal.value, 2310);
    w.auth.userRx.value = null;
    await settle();
    expect(w.log.meals, isEmpty);
  });
}
