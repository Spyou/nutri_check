import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:get_storage/get_storage.dart';
import 'package:http/http.dart' as http;
import 'package:openfoodfacts/openfoodfacts.dart';

import '../../domain/entities/food.dart';
import '../config/app_config.dart';

/// Every OpenFoodFacts request in the app goes through here.
class FoodLookupService {
  static const pageSize = 50;
  static const _ttl = Duration(minutes: 10);

  static const _fields = [
    ProductField.BARCODE,
    ProductField.NAME,
    ProductField.BRANDS,
    ProductField.CATEGORIES,
    ProductField.NUTRIMENTS,
    ProductField.IMAGES,
    ProductField.IMAGE_FRONT_URL,
    ProductField.IMAGE_FRONT_SMALL_URL,
    ProductField.SERVING_QUANTITY,
    ProductField.INGREDIENTS_TEXT,
    ProductField.NUTRISCORE,
    ProductField.NOVA_GROUP,
  ];

  final _box = GetStorage();

  /// Returns null when the barcode is not in the database.
  /// Throws when the request itself fails.
  Future<Food?> byBarcode(String code) async {
    final key = 'barcode_cache:$code';
    final cached = _read(key);
    if (cached != null && cached.isNotEmpty) return cached.first;

    final result = await OpenFoodAPIClient.getProductV3(
      ProductQueryConfiguration(
        code,
        language: OpenFoodFactsLanguage.ENGLISH,
        fields: _fields,
        // getProductV3 crashes on version 2 replies.
        version: ProductQueryVersion.v3,
      ),
    ).timeout(const Duration(seconds: 20));
    final product = result.product;
    if (product == null) return null;
    final food = fromProduct(product);
    if (food != null) _write(key, [food]);
    return food;
  }

  /// One page of foods with calories, most scanned first. Foods sold in India,
  /// or from everywhere when India has no match. [more] is false once there are
  /// no further pages.
  ///
  /// Uses the newer search service, which the openfoodfacts package does not
  /// cover. The old one often turns away people without an account.
  Future<({List<Food> foods, bool more})> search(
    String query, {
    int page = 1,
    int size = pageSize,
    bool india = true,
  }) async {
    final words = searchWords(query);
    if (words.isEmpty) return (foods: const <Food>[], more: false);
    final key = 'search_cache:3:$india:$words:$page:$size';
    final cached = _read(key);
    if (cached != null) return (foods: cached, more: cached.length >= size);

    final response = await http
        .get(
          Uri.https('search.openfoodfacts.org', '/search', {
            'q':
                '$words nutriments.energy-kcal_100g:[0 TO *]'
                '${india ? ' countries:"en:india"' : ''}',
            'langs': 'en',
            'sort_by': '-unique_scans_n',
            'page': '$page',
            'page_size': '$size',
            'fields': _fields.map((f) => f.offTag).join(','),
          }),
          headers: {'User-Agent': 'NutriCore/${AppConfig.version}'},
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw Exception('Food search failed: ${response.statusCode}');
    }
    final hits = jsonDecode(utf8.decode(response.bodyBytes))['hits'] as List;
    if (hits.isEmpty && page == 1 && india) {
      return search(query, size: size, india: false);
    }
    final foods = [for (final h in hits) ?fromHit(h as Map<String, dynamic>)];
    _write(key, foods);
    return (foods: foods, more: hits.length >= size);
  }

  /// Only words: symbols and capital AND, OR, NOT mean something to the search.
  @visibleForTesting
  static String searchWords(String query) => query
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true), ' ')
      .trim();

  /// Search results hold lists where a product has text.
  @visibleForTesting
  static Food? fromHit(Map<String, dynamic> hit) {
    String? text(Object? v) => v is List
        ? v.map((e) => '$e'.replaceFirst(RegExp('^[a-z]{2}:'), '')).join(',')
        : v as String?;
    try {
      return fromProduct(
        Product.fromJson({
          ...hit,
          'brands': text(hit['brands']),
          'categories': text(hit['categories']),
        }),
        frontPhoto: _frontOfHit(hit['images']),
      );
    } catch (_) {
      return null; // One odd product must not hide the rest.
    }
  }

  /// Null when the product has no name or no calories, so can't be logged.
  @visibleForTesting
  static Food? fromProduct(Product p, {String? frontPhoto}) {
    final name = p.productName?.trim() ?? '';
    double? per100(Nutrient n) =>
        p.nutriments?.getValue(n, PerSize.oneHundredGrams);
    final kcal = per100(Nutrient.energyKCal);
    if (name.isEmpty || kcal == null) return null;

    final serving = p.servingQuantity ?? 0;
    final grams = serving > 0 && serving <= 1000 ? serving : 100.0;
    final brand = p.brands?.split(',').first.trim() ?? '';
    final hasBrand =
        brand.isEmpty || name.toLowerCase().contains(brand.toLowerCase());

    return Food(
      name: hasBrand ? name : '$name, $brand',
      calories: kcal,
      proteins: per100(Nutrient.proteins) ?? 0,
      carbs: per100(Nutrient.carbohydrates) ?? 0,
      fat: per100(Nutrient.fat) ?? 0,
      fiber: per100(Nutrient.fiber) ?? 0,
      sugar: per100(Nutrient.sugars) ?? 0,
      // OpenFoodFacts reports sodium in grams.
      sodium: (per100(Nutrient.sodium) ?? 0) * 1000,
      grams: 100,
      imageUrl:
          photoUrl(
            p.barcode,
            frontPhoto ??
                p.images
                    ?.where((i) => i.field == ImageField.FRONT)
                    .firstOrNull
                    ?.imgid,
          ) ??
          p.imageFrontUrl ??
          p.imageFrontSmallUrl,
      barcode: p.barcode,
      category: categoryOf('$name ${p.categories ?? ''}'),
      nutriScore: _grade(p.nutriscore),
      nova: p.novaGroup,
      ingredients: p.ingredientsText,
    ).scaled(grams / 100);
  }

  static String? _frontOfHit(Object? images) {
    if (images case {'selected': {'front': final Map front}}) {
      for (final photo in [front['en'], ...front.values]) {
        if (photo case {'imgid': final Object id}) return '$id';
      }
    }
    return null;
  }

  /// OpenFoodFacts' own copy of its photos on Amazon, which stays up when its
  /// photo server does not. Null when the photo number is not known.
  @visibleForTesting
  static String? photoUrl(String? barcode, String? photo) {
    if (barcode == null || barcode.length < 9) return null;
    if (int.tryParse(photo ?? '') == null) return null;
    final c = barcode.padLeft(13, '0');
    return 'https://openfoodfacts-images.s3.eu-west-3.amazonaws.com/data/'
        '${c.substring(0, 3)}/${c.substring(3, 6)}/${c.substring(6, 9)}/'
        '${c.substring(9)}/$photo.400.jpg';
  }

  static String? _grade(String? g) {
    final v = g?.trim().toUpperCase() ?? '';
    return RegExp(r'^[A-E]$').hasMatch(v) ? v : null;
  }

  static const _categories = {
    'Sweets': ['chocolate', 'candy', 'sweet', 'cookie', 'biscuit', 'cake'],
    'Dairy': ['milk', 'cheese', 'yogurt', 'curd', 'dahi', 'paneer', 'lassi'],
    'Drinks': ['drink', 'juice', 'soda', 'cola', 'tea', 'coffee', 'beverage'],
    'Bakery': ['bread', 'bun', 'toast', 'croissant', 'muffin', 'bakery'],
    'Snacks': ['snack', 'chip', 'crisp', 'popcorn', 'cracker', 'namkeen'],
    'Meat': ['meat', 'chicken', 'mutton', 'fish', 'tuna', 'egg', 'seafood'],
    'Grains': ['cereal', 'rice', 'wheat', 'oat', 'pasta', 'noodle', 'atta'],
    'Fruits': ['fruit', 'apple', 'banana', 'orange', 'mango', 'grape'],
    'Vegetables': ['vegetable', 'carrot', 'spinach', 'tomato', 'potato'],
    'Nuts': ['nut', 'almond', 'cashew', 'walnut', 'pistachio'],
  };

  @visibleForTesting
  static String? categoryOf(String text) {
    final words = text
        .toLowerCase()
        .split(RegExp('[^a-z]+'))
        .expand((w) => [w, if (w.endsWith('s')) w.substring(0, w.length - 1)])
        .toSet();
    for (final e in _categories.entries) {
      if (e.value.any(words.contains)) return e.key;
    }
    return null;
  }

  List<Food>? _read(String key) {
    try {
      final raw = _box.read(key);
      if (raw is! Map || raw['foods'] is! List) return null;
      final age = DateTime.now().millisecondsSinceEpoch - (raw['at'] as int);
      if (age > _ttl.inMilliseconds) return null;
      return [
        for (final f in raw['foods'] as List)
          Food.fromJson(Map<String, dynamic>.from(f as Map)),
      ];
    } catch (_) {
      return null;
    }
  }

  void _write(String key, List<Food> foods) => _box.write(key, {
    'at': DateTime.now().millisecondsSinceEpoch,
    'foods': [for (final f in foods) f.toJson()],
  });
}
