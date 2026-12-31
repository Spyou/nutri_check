import 'package:get_storage/get_storage.dart';

import 'groq.dart';

/// Short, personal nutrition insights. Kept on the phone so opening the app
/// again doesn't ask again.
class InsightsService {
  static final InsightsService instance = InsightsService._();
  InsightsService._();

  static const _cacheKey = 'insights.daily';
  static const _cacheTtl = Duration(hours: 4);

  final _box = GetStorage();

  /// One-line personalized insight for the home dashboard. Cached for
  /// [_cacheTtl] so repeat home visits don't spam the API.
  Future<String?> dailyInsight({
    required double proteinGoalG,
    required int consumedKcal,
    required int goalKcal,
    required double proteinG,
    required double carbsG,
    required double fatG,
    required int mealsToday,
    required int streakDays,
    required List<double> weekCalories,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      final cached = _readCache(mealsToday);
      if (cached != null) return cached;
    }

    final prompt =
        '''
You are a concise, warm nutrition coach. Generate ONE short, personalized
insight (max 18 words) for the user based on today's data. No greetings,
no fluff. Speak directly. If data is sparse, encourage tracking. If on
track, acknowledge briefly. Mention specific numbers when helpful.

TODAY:
- Calories: $consumedKcal / $goalKcal kcal
- Protein: ${proteinG.toStringAsFixed(0)}g of ${proteinGoalG.toStringAsFixed(0)}g goal
- Carbs: ${carbsG.toStringAsFixed(0)}g
- Fat: ${fatG.toStringAsFixed(0)}g
- Meals logged today: $mealsToday
- Current streak: $streakDays days
- Last 7 days kcal: $weekCalories

Return ONLY the insight sentence. No quotes, no labels.
''';

    final text = await Groq.write(prompt);
    if (text == null) return null;
    _writeCache(text, mealsToday);
    return text;
  }

  /// Short weekly summary for the Progress page.
  /// Cached per-day so revisits are instant.
  Future<String?> weeklySummary({
    required List<double> weekCalories,
    required double avgProtein,
    required double avgCarbs,
    required double avgFat,
    required int activeDays,
    required double weightChangeKg,
    bool forceRefresh = false,
  }) async {
    final cacheKey = 'insights.weekly2.${_todayKey()}';
    if (!forceRefresh) {
      final cached = _box.read(cacheKey);
      if (cached is String && cached.isNotEmpty) return cached;
    }

    final prompt =
        '''
You are a concise nutrition coach. Write a weekly summary as 2 or 3 short
plain sentences, 45 words at most. No greeting, no lists, no markdown.
Cover the trend, the macros, then one recommendation.

DATA:
- kcal last 7 days: $weekCalories
- Avg protein/day: ${avgProtein.toStringAsFixed(0)}g
- Avg carbs/day: ${avgCarbs.toStringAsFixed(0)}g
- Avg fat/day: ${avgFat.toStringAsFixed(0)}g
- Active days tracked: $activeDays / 7
- Weight change: ${weightChangeKg.toStringAsFixed(1)} kg

Return ONLY the sentences.
''';
    final text = await Groq.write(prompt);
    if (text == null) return null;
    try {
      _box.write(cacheKey, text);
    } catch (_) {}
    return text;
  }

  /// Only reused while the same number of meals is logged on the same day.
  String? _readCache(int meals) {
    try {
      final raw = _box.read(_cacheKey);
      if (raw is! Map) return null;
      final savedAt = raw['savedAt'] as int?;
      final text = raw['text'] as String?;
      if (savedAt == null || text == null) return null;
      if (raw['for'] != '${_todayKey()}/$meals') return null;
      final age = DateTime.now().millisecondsSinceEpoch - savedAt;
      if (age > _cacheTtl.inMilliseconds) return null;
      return text;
    } catch (_) {
      return null;
    }
  }

  void _writeCache(String text, int meals) {
    try {
      _box.write(_cacheKey, {
        'savedAt': DateTime.now().millisecondsSinceEpoch,
        'text': text,
        'for': '${_todayKey()}/$meals',
      });
    } catch (_) {}
  }

  String _todayKey() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }
}
