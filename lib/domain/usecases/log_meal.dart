import '../entities/meal_entry.dart';

/// Adds [entry] to a day. The same food in the same meal grows the existing
/// entry instead of creating a second row.
List<MealEntry> logMeal(List<MealEntry> meals, MealEntry entry) {
  final i = meals.indexWhere(
    (m) =>
        m.type == entry.type &&
        m.name.trim().toLowerCase() == entry.name.trim().toLowerCase(),
  );
  if (i < 0) return [...meals, entry];

  final old = meals[i];
  return [
    ...meals.take(i),
    old.copyWith(
      servings: old.servings + entry.servings,
      calories: old.calories + entry.calories,
      proteins: old.proteins + entry.proteins,
      carbs: old.carbs + entry.carbs,
      fat: old.fat + entry.fat,
      fiber: old.fiber + entry.fiber,
      sugar: old.sugar + entry.sugar,
      sodium: old.sodium + entry.sodium,
      imageUrl: (old.imageUrl ?? '').isEmpty ? entry.imageUrl : old.imageUrl,
      notes: (entry.notes ?? '').isEmpty ? old.notes : entry.notes,
    ),
    ...meals.skip(i + 1),
  ];
}
