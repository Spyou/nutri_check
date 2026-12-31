import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../domain/entities/food.dart';
import 'groq.dart';

class MealPhotoException implements Exception {
  final String message;
  const MealPhotoException(this.message);
}

typedef MealEstimate = ({Food food, String confidence});

/// Works out what is on a plate from a photo.
class MealPhotoService {
  static const _prompt = '''
Analyze this meal image and return ONLY a JSON object, no prose, no markdown,
with this exact shape:
{
  "is_food": true,
  "meal_name": "Short name of the dish",
  "estimated_grams": 0,
  "confidence": "low" | "medium" | "high",
  "calories": 0,
  "protein": 0,
  "carbs": 0,
  "fat": 0,
  "fiber": 0,
  "sugar": 0,
  "sodium": 0,
  "ingredients": "Comma-separated main ingredients"
}

Rules:
- Many users are in India. Consider Indian dishes and use their usual names,
  e.g. poha (flattened rice), upma, idli, rajma chawal, chole, paratha.
- "is_food" is false when no food or drink is visible.
- "estimated_grams" is the total mass of food visible (NOT plate/bowl).
- All nutrient values are for the ENTIRE portion (not per 100g).
- "sodium" is in milligrams, all other nutrients in grams.
- "confidence" reflects how sure you are about identity AND portion:
  - "high" only when dish is unambiguous and portion has a clear reference.
  - "low" when the dish is mixed/occluded or scale is ambiguous.
- Integers for calories/estimated_grams; decimals allowed for the rest.
''';

  Future<MealEstimate> analyze(Uint8List jpeg) async {
    if (!Groq.isSetUp) {
      throw const MealPhotoException('Photo scanning is not set up.');
    }
    final String text;
    try {
      text = await Groq.readImage(_prompt, jpeg);
    } on GroqException catch (e) {
      throw MealPhotoException(
        e.status == 429
            ? 'Too many scans. Try again in a minute.'
            : 'Photo scanning is not working right now. '
                  'Search for the food instead.',
      );
    } catch (_) {
      throw const MealPhotoException(
        'No connection. Check your internet and try again.',
      );
    }
    try {
      return parse(text);
    } on MealPhotoException {
      rethrow;
    } catch (_) {
      throw const MealPhotoException(
        'Could not read that photo. Try again with more light.',
      );
    }
  }

  @visibleForTesting
  static MealEstimate parse(String text) {
    final json =
        jsonDecode(
              text.substring(text.indexOf('{'), text.lastIndexOf('}') + 1),
            )
            as Map<String, dynamic>;
    double n(String k) {
      final v = json[k];
      final d = v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
      return d.isFinite && d > 0 ? d : 0;
    }

    final name = json['meal_name']?.toString().trim() ?? '';
    if (json['is_food'] == false || name.isEmpty || n('calories') <= 0) {
      throw const MealPhotoException('No food found in that photo.');
    }
    final grams = n('estimated_grams');
    final confidence = json['confidence']?.toString().toLowerCase() ?? '';
    return (
      food: Food(
        name: name,
        calories: n('calories'),
        proteins: n('protein'),
        carbs: n('carbs'),
        fat: n('fat'),
        fiber: n('fiber'),
        sugar: n('sugar'),
        sodium: n('sodium'),
        grams: grams > 0 ? grams.clamp(1, 3000).toDouble() : null,
        ingredients: json['ingredients']?.toString(),
      ),
      confidence: const {'low', 'medium', 'high'}.contains(confidence)
          ? confidence
          : 'low',
    );
  }

  static Future<Directory> _folder() async =>
      Directory('${(await getApplicationDocumentsDirectory()).path}/meals');

  /// Keeps the photo on this phone so the meal shows it later.
  // This phone only; upload if meals should show photos on others
  static Future<String> keep(Uint8List jpeg) async {
    final dir = await (await _folder()).create(recursive: true);
    final name = DateTime.now().microsecondsSinceEpoch;
    return (await File('${dir.path}/$name.jpg').writeAsBytes(jpeg)).path;
  }

  static Future<void> deleteAll() async {
    final dir = await _folder();
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}
