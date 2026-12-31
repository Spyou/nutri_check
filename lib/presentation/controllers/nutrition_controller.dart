import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import '../../core/config/app_config.dart';
import '../../core/utils/say.dart';
import '../../domain/entities/daily_intake.dart';
import '../../domain/entities/food.dart';
import '../../domain/entities/meal_entry.dart';
import '../../domain/repositories/nutrition_repository.dart';
import '../../domain/repositories/preferences_repository.dart';
import '../../domain/usecases/log_meal.dart';
import 'auth_controller.dart';
import 'profile_controller.dart';

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// The food log: one selected day, live, plus the last few weeks.
class NutritionController extends GetxController {
  NutritionController(this._repo, this._prefs);

  final NutritionRepository _repo;
  final PreferencesRepository _prefs;
  final _box = GetStorage();
  final _auth = Get.find<AuthController>();

  static const _favouritesKey = 'favorite_meals_v1';
  static const _scannedKey = 'scanned_foods_v1';
  static const _oldScannedKey = 'recent_products_v3';
  static const _historyDays = 35;

  final selectedDate = dateOnly(DateTime.now()).obs;
  late final day = _emptyDay(selectedDate.value).obs;

  /// Logged days of the last five weeks, by date.
  final history = <DateTime, DailyIntake>{}.obs;

  final calorieGoal = AppConfig.defaultCalorieGoal.obs;
  final proteinGoal = AppConfig.defaultProteinGoal.obs;
  final carbGoal = AppConfig.defaultCarbGoal.obs;
  final fatGoal = AppConfig.defaultFatGoal.obs;
  final waterGoal = AppConfig.defaultWaterGoal.obs;

  final favourites = <Food>[].obs;
  final scanned = <Food>[].obs;

  StreamSubscription<DailyIntake>? _watching;
  Worker? _userWorker;
  late final AppLifecycleListener _lifecycle;
  DateTime _today = dateOnly(DateTime.now());

  Future<void> _queue = Future.value();
  int _pending = 0;
  DailyIntake? _missed;

  String? get _uid => _auth.user?.uid;
  List<MealEntry> get meals => day.value.meals;
  bool get isShowingToday => selectedDate.value == dateOnly(DateTime.now());

  /// The day's calorie goal. Activity from Health Connect is only known for
  /// today, so only today's goal grows with it.
  double get dayGoal => calorieGoal.value + (isShowingToday ? _burned : 0);
  double get _burned => Get.isRegistered<ProfileController>()
      ? Get.find<ProfileController>().healthActiveCaloriesToday.value
      : 0;

  @override
  void onInit() {
    super.onInit();
    _userWorker = ever<User?>(_auth.userRx, (_) => _onUserChanged());
    // Covers the app being left open past midnight.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        final now = dateOnly(DateTime.now());
        if (now == _today) return;
        _today = now;
        showDate(now);
      },
    );
    _onUserChanged();
  }

  @override
  void onClose() {
    _watching?.cancel();
    _userWorker?.dispose();
    _lifecycle.dispose();
    super.onClose();
  }

  void _onUserChanged() {
    _watching?.cancel();
    history.clear();
    selectedDate.value = dateOnly(DateTime.now());
    day.value = _emptyDay(selectedDate.value);
    calorieGoal.value = AppConfig.defaultCalorieGoal;
    proteinGoal.value = AppConfig.defaultProteinGoal;
    carbGoal.value = AppConfig.defaultCarbGoal;
    fatGoal.value = AppConfig.defaultFatGoal;
    waterGoal.value = AppConfig.defaultWaterGoal;
    favourites.clear();
    scanned.clear();
    if (_uid == null) return;
    favourites.assignAll(_readFoods(_favouritesKey));
    scanned.assignAll(
      _box.hasData(_scannedKey) ? _readFoods(_scannedKey) : _oldScans(),
    );
    _watch();
    unawaited(_loadGoals());
    unawaited(_loadHistory());
  }

  Future<void> reload() => Future.wait([_loadGoals(), _loadHistory()]);

  // The day on screen ------------------------------------------------------

  DailyIntake _emptyDay(DateTime date) =>
      DailyIntake(id: '', userId: _uid ?? '', date: date);

  void showDate(DateTime date) {
    final d = dateOnly(date);
    if (d == selectedDate.value) return;
    selectedDate.value = d;
    day.value = history[d] ?? _emptyDay(d);
    _watch();
  }

  void _watch() {
    _watching?.cancel();
    final uid = _uid;
    if (uid == null) return;
    final date = selectedDate.value;
    _missed = null;
    _watching = _repo
        .watchDailyIntake(uid, date)
        .listen(
          // While edits are being saved the screen is already ahead of what
          // is stored, so hold updates back until they catch up.
          (d) => _pending > 0 ? _missed = d : _show(d, date),
          onError: (Object e) {
            if (kDebugMode) print('Day stream error: $e');
          },
        );
  }

  void _show(DailyIntake d, DateTime date) {
    if (selectedDate.value == date) day.value = d;
    if (d.meals.isEmpty && d.waterIntake == 0) {
      history.remove(date);
    } else {
      history[date] = d;
    }
  }

  /// Shows [change] at once, then saves it. Edits are saved one at a time so
  /// they can't overwrite each other. Gives back the day as it was before.
  Future<DailyIntake?> _edit(
    DailyIntake Function(DailyIntake) change, {
    DateTime? on,
  }) {
    final uid = _uid;
    final date = on ?? selectedDate.value;
    if (uid == null) return Future.value();
    if (date == selectedDate.value) _show(change(day.value), date);

    _pending++;
    final saved = _queue.then((_) => _repo.editDay(uid, date, change)).then((
      result,
    ) {
      _pending--;
      if (result.isFailure) {
        if (kDebugMode) print('Saving failed: ${result.failure.message}');
        say('Could not save. Check your connection.');
        _watch(); // Shows what is really stored.
        return null;
      }
      final missed = _missed;
      if (_pending == 0 && missed != null) {
        _missed = null;
        _show(missed, selectedDate.value);
      }
      return result.value;
    });
    _queue = saved.then((_) {}, onError: (_) {});
    return saved;
  }

  /// Puts back the meals from before an edit.
  VoidCallback _undo(Future<DailyIntake?> edit, DateTime date) => () async {
    final before = await edit;
    if (before != null) {
      unawaited(_edit((d) => d.copyWith(meals: before.meals), on: date));
    }
  };

  void _editMeals(
    String message,
    List<MealEntry> Function(List<MealEntry>) change,
  ) {
    final date = selectedDate.value;
    final edit = _edit((d) => d.copyWith(meals: change(d.meals)));
    say(message, undo: _undo(edit, date));
  }

  String _newId([int i = 0]) =>
      '${DateTime.now().microsecondsSinceEpoch}${i == 0 ? '' : '_$i'}';

  void addFood(
    Food food,
    MealType type, {
    double servings = 1,
    String? notes,
  }) {
    final entry = food.toMeal(
      id: _newId(),
      type: type,
      servings: servings,
      notes: notes,
    );
    final grown = meals.any(
      (m) => m.type == type && Food.fromMeal(m).key == food.key,
    );
    _editMeals(
      grown
          ? 'Added to ${food.name}'
          : 'Added to ${type.label.toLowerCase()}',
      (list) => logMeal(list, entry),
    );
  }

  void updateMeal(MealEntry meal) => _editMeals('Saved', (list) {
    return [for (final m in list) m.id == meal.id ? meal : m];
  });

  void deleteMeal(MealEntry meal) => _editMeals(
    'Deleted',
    (list) => list.where((m) => m.id != meal.id).toList(),
  );

  void clearDay() => _editMeals('Meals removed', (_) => const []);

  Future<void> copyPreviousDay() async {
    final uid = _uid;
    if (uid == null) return;
    final to = selectedDate.value;
    final from = DateTime(to.year, to.month, to.day - 1);
    final result = await _repo.getDailyIntake(uid, from);
    final source = result.isSuccess ? result.value.meals : const <MealEntry>[];
    if (source.isEmpty) return say('No meals the day before');
    if (selectedDate.value != to) return;
    var i = 0;
    final copies = [
      for (final m in source)
        Food.fromMeal(m).toMeal(
          id: _newId(++i),
          type: m.type,
          servings: m.servings,
          notes: m.notes,
          timestamp: DateTime(
            to.year,
            to.month,
            to.day,
            m.timestamp.hour,
            m.timestamp.minute,
          ),
        ),
    ];
    _editMeals(
      'Copied ${copies.length} ${copies.length == 1 ? 'meal' : 'meals'}',
      (list) => copies.fold(list, logMeal),
    );
  }

  void changeWater(int by) => _edit(
    (d) => d.copyWith(waterIntake: (d.waterIntake + by).clamp(0, 20)),
  );

  /// Weight belongs to today, whichever day is on screen.
  void saveWeight(double kg) => _edit(
    (d) => d.copyWith(weight: kg),
    on: dateOnly(DateTime.now()),
  );

  // Foods to pick from -----------------------------------------------------

  /// Foods eaten lately and products scanned, newest first, each one once.
  List<Food> get recentFoods {
    final days = history.keys.toList()..sort((a, b) => b.compareTo(a));
    return {
      for (final d in days)
        for (final m in history[d]!.meals.reversed) Food.fromMeal(m),
      ...scanned,
    }.take(40).toList();
  }

  void toggleFavourite(Food food) {
    if (!favourites.remove(food)) favourites.insert(0, food);
    _writeFoods(_favouritesKey, favourites);
  }

  void rememberScan(Food food) {
    scanned
      ..remove(food)
      ..insert(0, food);
    if (scanned.length > 50) scanned.removeLast();
    _writeFoods(_scannedKey, scanned);
  }

  void _writeFoods(String key, List<Food> foods) =>
      _box.write(key, [for (final f in foods) jsonEncode(f.toJson())]);

  List<Food> _readFoods(String key) {
    final raw = _box.read(key);
    if (raw is! List) return const [];
    final foods = <Food>{};
    for (final item in raw) {
      try {
        final map = item is String ? jsonDecode(item) : item;
        foods.add(Food.fromJson(Map<String, dynamic>.from(map as Map)));
      } catch (_) {
        // One unreadable entry shouldn't lose the rest.
      }
    }
    return foods.toList();
  }

  /// Scan history saved by versions before 2.0, per 100 g.
  List<Food> _oldScans() {
    final raw = _box.read(_oldScannedKey);
    if (raw is! List) return const [];
    final foods = <Food>{};
    for (final item in raw.whereType<Map>()) {
      final n = item['nutrition'];
      final name = item['productName']?.toString().trim() ?? '';
      if (n is! Map || name.isEmpty) continue;
      foods.add(
        Food.fromJson({
          'name': name,
          'calories': n['energy-kcal'],
          'proteins': n['proteins'],
          'carbs': n['carbohydrates'],
          'fat': n['fat'],
          'fiber': n['fiber'],
          'sugar': n['sugars'],
          'sodium': ((n['sodium'] as num?) ?? 0) * 1000,
          'grams': 100,
          'imageUrl': item['imageFrontUrl'],
          'barcode': item['barcode'],
          'ingredients': item['ingredientsText'],
        }),
      );
    }
    return foods.toList();
  }

  // Goals and history ------------------------------------------------------

  Future<void> _loadGoals() async {
    final uid = _uid;
    if (uid == null) return;
    final result = await _prefs.getPreferences(uid);
    if (uid != _uid || result.isFailure) return;
    final p = result.value;
    calorieGoal.value = p.calorieGoal;
    proteinGoal.value = p.proteinGoal;
    carbGoal.value = p.carbGoal;
    fatGoal.value = p.fatGoal;
    waterGoal.value = p.waterGoal;
  }

  Future<void> _loadHistory() async {
    final uid = _uid;
    if (uid == null) return;
    final now = DateTime.now();
    final result = await _repo.getIntakeBetween(
      uid,
      DateTime(now.year, now.month, now.day - _historyDays),
      DateTime(now.year, now.month, now.day + 1),
    );
    if (uid != _uid || result.isFailure) return;
    final shown = selectedDate.value;
    history.assignAll({
      for (final d in result.value)
        // The day on screen is live, so it is newer than this answer.
        if (dateOnly(d.date) != shown) dateOnly(d.date): d,
      if (meals.isNotEmpty || day.value.waterIntake > 0) shown: day.value,
    });
  }

  Future<void> updateGoals({
    double? calories,
    double? proteins,
    double? carbs,
    double? fats,
  }) async {
    if (calories != null) calorieGoal.value = calories;
    if (proteins != null) proteinGoal.value = proteins;
    if (carbs != null) carbGoal.value = carbs;
    if (fats != null) fatGoal.value = fats;
    final uid = _uid;
    if (uid == null) return;
    final result = await _prefs.updateGoals(
      uid,
      calorieGoal: calorieGoal.value,
      proteinGoal: proteinGoal.value,
      carbGoal: carbGoal.value,
      fatGoal: fatGoal.value,
    );
    if (result.isFailure) say('Could not save your goals. Try again.');
  }
}
