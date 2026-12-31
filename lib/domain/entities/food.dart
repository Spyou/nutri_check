import 'package:equatable/equatable.dart';

import 'meal_entry.dart';

/// Something that can be logged. All nutrition values are for one serving.
class Food extends Equatable {
  final String name;
  final double calories;
  final double proteins;
  final double carbs;
  final double fat;
  final double fiber;
  final double sugar;

  /// Milligrams.
  final double sodium;

  /// Weight of one serving. Null when unknown, e.g. for food typed by hand.
  final double? grams;
  final String? imageUrl;
  final String? barcode;
  final String? category;
  final String? nutriScore;
  final int? nova;
  final String? ingredients;

  const Food({
    required this.name,
    required this.calories,
    this.proteins = 0,
    this.carbs = 0,
    this.fat = 0,
    this.fiber = 0,
    this.sugar = 0,
    this.sodium = 0,
    this.grams,
    this.imageUrl,
    this.barcode,
    this.category,
    this.nutriScore,
    this.nova,
    this.ingredients,
  });

  factory Food.fromMeal(MealEntry m) {
    final s = m.servings > 0 ? m.servings : 1.0;
    return Food(
      name: m.name,
      calories: m.calories / s,
      proteins: m.proteins / s,
      carbs: m.carbs / s,
      fat: m.fat / s,
      fiber: m.fiber / s,
      sugar: m.sugar / s,
      sodium: m.sodium / s,
      grams: m.servingGrams,
      imageUrl: m.imageUrl,
    );
  }

  /// Field names match the favourites saved by older versions of the app.
  factory Food.fromJson(Map<String, dynamic> j) {
    double n(String k) => (j[k] as num?)?.toDouble() ?? 0;
    String? s(String k) {
      final v = j[k]?.toString().trim() ?? '';
      return v.isEmpty ? null : v;
    }

    return Food(
      name: s('name') ?? 'Food',
      calories: n('calories'),
      proteins: n('proteins'),
      carbs: n('carbs'),
      fat: n('fat'),
      fiber: n('fiber'),
      sugar: n('sugar'),
      sodium: n('sodium'),
      grams: (j['grams'] as num?)?.toDouble(),
      imageUrl: s('imageUrl'),
      barcode: s('barcode'),
      category: s('category'),
      nutriScore: s('nutriScore'),
      nova: (j['nova'] as num?)?.toInt(),
      ingredients: s('ingredients'),
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'calories': calories,
    'proteins': proteins,
    'carbs': carbs,
    'fat': fat,
    'fiber': fiber,
    'sugar': sugar,
    'sodium': sodium,
    'grams': grams,
    'imageUrl': imageUrl,
    'barcode': barcode,
    'category': category,
    'nutriScore': nutriScore,
    'nova': nova,
    'ingredients': ingredients,
  };

  MealEntry toMeal({
    required String id,
    required MealType type,
    double servings = 1,
    String? notes,
    DateTime? timestamp,
  }) => MealEntry(
    id: id,
    name: name,
    type: type,
    servings: servings,
    servingGrams: grams,
    calories: calories * servings,
    proteins: proteins * servings,
    carbs: carbs * servings,
    fat: fat * servings,
    fiber: fiber * servings,
    sugar: sugar * servings,
    sodium: sodium * servings,
    notes: notes,
    imageUrl: imageUrl,
    timestamp: timestamp,
  );

  /// The same food with every value multiplied, e.g. from 100 g to 250 g.
  Food scaled(double by) => Food(
    name: name,
    calories: calories * by,
    proteins: proteins * by,
    carbs: carbs * by,
    fat: fat * by,
    fiber: fiber * by,
    sugar: sugar * by,
    sodium: sodium * by,
    grams: grams == null ? null : grams! * by,
    imageUrl: imageUrl,
    barcode: barcode,
    category: category,
    nutriScore: nutriScore,
    nova: nova,
    ingredients: ingredients,
  );

  /// Two foods with the same name count as the same food everywhere.
  String get key => name.trim().toLowerCase();

  @override
  List<Object?> get props => [key];
}
