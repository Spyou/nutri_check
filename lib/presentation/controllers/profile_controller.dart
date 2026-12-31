import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:nutri_check/core/services/cloudinary_service.dart';
import 'package:nutri_check/core/services/health_connect_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:nutri_check/core/errors/failures.dart';
import 'package:nutri_check/core/utils/say.dart';
import 'package:nutri_check/core/services/meal_photo_service.dart';
import 'package:nutri_check/domain/entities/user_profile.dart';
import 'package:nutri_check/domain/usecases/current_streak.dart';
import 'package:nutri_check/presentation/pages/auth/login_page.dart';
import 'package:nutri_check/data/mappers/nutrition_mapper.dart';
import 'package:nutri_check/presentation/services/reminder_service.dart';
import 'package:nutri_check/domain/repositories/user_repository.dart';
import 'package:nutri_check/domain/repositories/nutrition_repository.dart';
import 'package:nutri_check/domain/repositories/preferences_repository.dart';

import '../../data/models/user_model.dart';
import 'auth_controller.dart';
import 'nutrition_controller.dart';

class ProfileController extends GetxController {
  final UserRepository _userRepository;
  final NutritionRepository _nutritionRepository;
  final PreferencesRepository _preferencesRepository;

  ProfileController({
    required UserRepository userRepository,
    required NutritionRepository nutritionRepository,
    required PreferencesRepository preferencesRepository,
  })  : _userRepository = userRepository,
        _nutritionRepository = nutritionRepository,
        _preferencesRepository = preferencesRepository;

  var isLoading = false.obs;
  var profileImageUrl = ''.obs;
  var userName = ''.obs;
  var userEmail = ''.obs;
  var userBio = ''.obs;
  var currentWeight = 70.0.obs;
  var targetWeight = 65.0.obs;
  var height = 175.0.obs;
  var age = 25.obs;
  var gender = 'Male'.obs;
  var joinDate = DateTime.now().obs;

  // Persisted activity-level choice (set during onboarding or profile
  // edit). One of: sedentary | light | moderate | active | very_active.
  // This is distinct from the derived `activityLevel` getter at the
  // bottom of the controller, which is computed from streak length and
  // represents app engagement, not exercise intensity.
  var activityLevelChoice = 'moderate'.obs;


  var totalMealsLogged = 0.obs;
  var totalCaloriesConsumed = 0.0.obs;
  var streakDays = 0.obs;
  var bestStreakDays = 0.obs;

  /// Rolling weight history (most-recent-last), populated from local
  /// `weight_history` storage entries shaped as `"YYYY-MM-DD:weight"`.
  /// Shape: `RxList<double>` capped at 30 entries (one per day).
  /// Consumers that need date-stamped pairs should read `storage.read('weight_history')`
  /// directly and split each entry on `:` -> `[dateString, weightString]`.
  var totalDaysTracked = 0.obs;

  var isSaving = false.obs;
  var isUploadingImage = false.obs;
  var isExporting = false.obs;

  // Health Connect mirror state. `healthAvailable` distinguishes "device
  // doesn't support it" (hide the card / show an unsupported message) from
  // "supported but not yet granted" (show a Connect CTA).
  final RxBool healthAvailable = false.obs;
  final RxBool healthConnected = false.obs;
  final RxInt healthStepsToday = 0.obs;
  final RxDouble healthActiveCaloriesToday = 0.0.obs;
  final RxnDouble healthLatestWeightKg = RxnDouble();
  final RxBool isSyncingHealth = false.obs;


  final ImagePicker _picker = ImagePicker();
  final storage = GetStorage();

  static const String _achievementsStorageKey = 'achievements_unlocks';
  static const String _goalHitDaysStorageKey = 'goal_hit_days';

  // Map of achievement key -> unlock epoch millis. Empty = never unlocked.
  final RxMap<String, int> achievementUnlocks = <String, int>{}.obs;

  // Set of YYYY-MM-DD strings where the user hit their calorie goal.
  final RxSet<String> goalHitDays = <String>{}.obs;

  // Reactive list of all achievements with computed state (read by the UI).
  // Each entry: { key, title, description, icon, unlocked, unlockedAt,
  // progress, progressMax }.
  final RxList<Map<String, dynamic>> achievements =
      <Map<String, dynamic>>[].obs;

  static const List<Map<String, dynamic>> _catalog = [
    {
      'key': 'first_meal',
      'title': 'First bite',
      'description': 'Log your first meal',
    },
    {
      'key': 'week_streak',
      'title': '7-day streak',
      'description': 'Log meals 7 days in a row',
    },
    {
      'key': 'month_streak',
      'title': '30-day streak',
      'description': 'Log meals 30 days in a row',
    },
    {
      'key': 'hundred_meals',
      'title': '100 meals',
      'description': 'Log 100 meals in total',
    },
    {
      'key': 'goal_hit_once',
      'title': 'On target',
      'description': 'Hit your calorie goal in a single day',
    },
    {
      'key': 'goal_hit_week',
      'title': 'Consistent week',
      'description': 'Hit your calorie goal on 5 days within a week',
    },
    {
      'key': 'weight_logged',
      'title': 'Step on the scale',
      'description': 'Log your weight for the first time',
    },
    {
      'key': 'half_year',
      'title': 'Half-year hero',
      'description': 'Log meals 180 days in a row',
    },
  ];

  var profileCompleteness = 0.0.obs;
  // Human-readable list of profile fields the user has not yet filled in.
  // The UI may surface these as a checklist when completeness < 100%.
  final RxList<String> missingProfileFields = <String>[].obs;

  final List<Worker> _workers = [];
  UserProfile? _cachedProfile;

  @override
  void onInit() {
    super.onInit();
    _initializeController();
  }

  @override
  void onClose() {
    for (final worker in _workers) {
      worker.dispose();
    }
    super.onClose();
  }

  Future<void> _initializeController() async {
    try {
      await _loadCachedData();
      await _loadUserProfile();
      await _loadUserStats();
      _setupReactiveListeners();
      _setupNutritionListeners();
      _calculateProfileCompleteness();
      await _loadAchievementsState();
      _setupAchievementListeners();
      _checkAchievements();
      // Best-effort: pull Health Connect state once the auth-backed
      // profile has loaded. Failures here are silent — the card surfaces
      // a Connect CTA when permissions aren't granted yet.
      unawaited(refreshHealthData());
    } catch (e) {
      _showErrorSnackbar('Failed to initialize profile');
    }
  }

  /// Refreshes the Health Connect mirror. Safe to call any time: returns
  /// quickly when the platform doesn't support Health Connect or the user
  /// hasn't granted permissions yet. Errors are swallowed because this is
  /// an enrichment feature, not a critical path.
  Future<void> refreshHealthData() async {
    if (isSyncingHealth.value) return;
    isSyncingHealth.value = true;
    try {
      final svc = HealthConnectService.instance;
      final available = await svc.isAvailable();
      healthAvailable.value = available;
      if (!available) {
        healthConnected.value = false;
        return;
      }
      final connected = await svc.hasPermissions();
      healthConnected.value = connected;
      if (!connected) return;

      final results = await Future.wait<dynamic>([
        svc.readStepsForDay(DateTime.now()),
        svc.readActiveCaloriesToday(),
        svc.readLatestWeightKg(),
      ]);
      healthStepsToday.value = (results[0] as int);
      healthActiveCaloriesToday.value = (results[1] as double);
      healthLatestWeightKg.value = results[2] as double?;
    } catch (e) {
      if (kDebugMode) {
        print('refreshHealthData error: $e');
      }
    } finally {
      isSyncingHealth.value = false;
    }
  }

  /// Drives the system permission prompt. Returns whether all requested
  /// reads were granted. After a successful grant we immediately pull
  /// the initial snapshot so the card has data to show.
  Future<bool> connectHealth() async {
    final svc = HealthConnectService.instance;
    final granted = await svc.requestPermissions();
    if (granted) {
      await refreshHealthData();
    } else {
      // The user may have granted partial access; re-check so the UI
      // reflects the actual state instead of staying in the CTA branch.
      await refreshHealthData();
    }
    return granted;
  }

  Future<void> disconnectHealth() async {
    try {
      await HealthConnectService.instance.disconnect();
      healthConnected.value = false;
      healthStepsToday.value = 0;
      healthActiveCaloriesToday.value = 0;
      healthLatestWeightKg.value = null;
    } catch (e) {
      if (kDebugMode) print('disconnectHealth error: $e');
      say('Could not disconnect. Remove access in Health Connect.');
    }
  }

  /// Opens the Play Store to install or update the Health Connect app.
  /// Used when [healthAvailable] is false — the device might be missing
  /// the provider entirely or running an outdated build.
  Future<void> installHealthConnect() async {
    try {
      isSyncingHealth.value = true;
      await HealthConnectService.instance.openPlayStoreForInstall();
      await Future.delayed(const Duration(seconds: 1));
      await refreshHealthData();
    } catch (e) {
      if (kDebugMode) {
        print('installHealthConnect error: $e');
      }
    } finally {
      isSyncingHealth.value = false;
    }
  }

  void _setupAchievementListeners() {
    _workers.addAll([
      ever<int>(totalMealsLogged, (_) => _checkAchievements()),
      ever<int>(streakDays, (_) => _checkAchievements()),
      ever<double>(currentWeight, (_) => _checkAchievements()),
      ever(weightLog, (_) => _checkAchievements()),
    ]);
    try {
      if (Get.isRegistered<NutritionController>()) {
        final nc = Get.find<NutritionController>();
        _workers.add(ever(
          nc.day,
          (_) => _checkCalorieGoalHit(),
        ));
      }
    } catch (_) {}
  }

  Future<void> _loadAchievementsState() async {
    try {
      final raw = storage.read(_achievementsStorageKey);
      if (raw is Map) {
        achievementUnlocks.assignAll(
          raw.map((k, v) => MapEntry(k.toString(), (v as num).toInt())),
        );
      }
      final days = storage.read(_goalHitDaysStorageKey);
      if (days is List) {
        goalHitDays.assignAll(days.map((e) => e.toString()).toSet());
      }
    } catch (_) {}
  }

  Future<void> _persistAchievements() async {
    try {
      await storage.write(
        _achievementsStorageKey,
        Map<String, int>.from(achievementUnlocks),
      );
    } catch (_) {}
  }

  Future<void> _persistGoalHitDays() async {
    try {
      final list = goalHitDays.toList()..sort();
      await storage.write(_goalHitDaysStorageKey, list);
    } catch (_) {}
  }

  void _checkCalorieGoalHit() {
    if (!Get.isRegistered<NutritionController>()) return;
    final nc = Get.find<NutritionController>();
    if (!nc.isShowingToday) return;
    final consumed = nc.day.value.totalCalories;
    final goal = nc.calorieGoal.value;
    if (goal <= 0) return;
    final ratio = consumed / goal;
    if (ratio >= 0.95 && ratio <= 1.05) {
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      if (!goalHitDays.contains(today)) {
        goalHitDays.add(today);
        _persistGoalHitDays();
        _checkAchievements();
      }
    }
  }

  void _checkAchievements() {
    final newlyUnlocked = <String>[];
    for (final def in _catalog) {
      final key = def['key'] as String;
      if (achievementUnlocks.containsKey(key)) continue;
      if (_evaluate(key)) {
        achievementUnlocks[key] = DateTime.now().millisecondsSinceEpoch;
        newlyUnlocked.add(key);
      }
    }
    if (newlyUnlocked.isNotEmpty) {
      _persistAchievements();
      for (final key in newlyUnlocked.take(2)) {
        final def = _catalog.firstWhere((e) => e['key'] == key);
        HapticFeedback.mediumImpact();
        say('${def['title']} — ${def['description']}');
      }
    }
    _refreshAchievementsList();
  }

  bool _evaluate(String key) {
    final meals = totalMealsLogged.value;
    final streak = streakDays.value;
    switch (key) {
      case 'first_meal':
        return meals >= 1;
      case 'week_streak':
        return streak >= 7;
      case 'month_streak':
        return streak >= 30;
      case 'half_year':
        return streak >= 180;
      case 'hundred_meals':
        return meals >= 100;
      case 'goal_hit_once':
        return goalHitDays.isNotEmpty;
      case 'goal_hit_week':
        return _hasGoalHitWeek(goalHitDays.toList()..sort());
      case 'weight_logged':
        return weightLog.isNotEmpty;
      default:
        return false;
    }
  }

  bool _hasGoalHitWeek(List<String> sortedDays) {
    if (sortedDays.length < 5) return false;
    final set = sortedDays.toSet();
    for (final d in sortedDays) {
      final date = DateTime.tryParse(d);
      if (date == null) continue;
      int count = 0;
      for (int i = 0; i < 7; i++) {
        final check = date.subtract(Duration(days: i));
        final k = DateFormat('yyyy-MM-dd').format(check);
        if (set.contains(k)) count++;
      }
      if (count >= 5) return true;
    }
    return false;
  }

  void _refreshAchievementsList() {
    achievements.assignAll(_catalog.map((def) {
      final key = def['key'] as String;
      final unlockedAt = achievementUnlocks[key];
      final progress = _progressFor(key);
      return {
        'key': key,
        'title': def['title'],
        'description': def['description'],
        'icon': _iconFor(key),
        'unlocked': unlockedAt != null,
        'unlockedAt': unlockedAt == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(unlockedAt),
        'progress': progress['current'],
        'progressMax': progress['max'],
      };
    }).toList());
  }

  Map<String, int> _progressFor(String key) {
    final meals = totalMealsLogged.value;
    final streak = streakDays.value;
    switch (key) {
      case 'first_meal':
        return {'current': meals.clamp(0, 1), 'max': 1};
      case 'week_streak':
        return {'current': streak.clamp(0, 7), 'max': 7};
      case 'month_streak':
        return {'current': streak.clamp(0, 30), 'max': 30};
      case 'half_year':
        return {'current': streak.clamp(0, 180), 'max': 180};
      case 'hundred_meals':
        return {'current': meals.clamp(0, 100), 'max': 100};
      case 'goal_hit_once':
        return {'current': goalHitDays.length.clamp(0, 1), 'max': 1};
      case 'goal_hit_week':
        return {'current': 0, 'max': 5};
      case 'weight_logged':
        return {'current': weightLog.isEmpty ? 0 : 1, 'max': 1};
      default:
        return {'current': 0, 'max': 1};
    }
  }

  IconData _iconFor(String key) {
    switch (key) {
      case 'first_meal':
        return Icons.emoji_food_beverage_rounded;
      case 'week_streak':
        return Icons.local_fire_department_rounded;
      case 'month_streak':
        return Icons.whatshot_rounded;
      case 'hundred_meals':
        return Icons.restaurant_menu_rounded;
      case 'goal_hit_once':
        return Icons.flag_rounded;
      case 'goal_hit_week':
        return Icons.workspace_premium_rounded;
      case 'weight_logged':
        return Icons.monitor_weight_outlined;
      case 'half_year':
        return Icons.military_tech_rounded;
      default:
        return Icons.emoji_events_rounded;
    }
  }

  /// Weight by day, oldest first. Kept on the phone and on the saved day, so
  /// it survives signing out.
  final weightLog = <DateTime, double>{}.obs;

  Future<void> updateWeight(double kg) async {
    currentWeight.value = kg;
    _logWeight(kg);
    Get.find<NutritionController>().saveWeight(kg);
    await storage.write('user_weight', kg);
    await _saveWeightToRepo(kg);
  }

  void _logWeight(double kg) {
    final now = DateTime.now();
    _mergeWeights({DateTime(now.year, now.month, now.day): kg});
  }

  /// Adds [weights], replacing any on the same day.
  void _mergeWeights(Map<DateTime, double> weights) {
    final all = {...weightLog, ...weights};
    final days = all.keys.toList()..sort();
    weightLog.assignAll({for (final d in days) d: all[d]!});
    storage.write('weight_history', [
      for (final e in weightLog.entries)
        '${DateFormat('yyyy-MM-dd').format(e.key)}:${e.value}',
    ]);
  }

  void _loadWeightHistory() {
    final raw = storage.read('weight_history');
    if (raw is! List) return;
    weightLog.assignAll({
      for (final entry in raw.map((e) => e.toString().split(':')))
        if (entry.length == 2 &&
            DateTime.tryParse(entry[0]) != null &&
            double.tryParse(entry[1]) != null)
          DateTime.parse(entry[0]): double.parse(entry[1]),
    });
  }

  /// Meals and kcal per logged day. The single source for every lifetime
  /// stat, so streak, totals and achievements can't disagree.
  // One-year window; use a stored counter if lifetime totals matter
  final Map<DateTime, ({int meals, double kcal})> _loggedDays = {};
  String? _loggedDaysUid;

  void _setupNutritionListeners() {
    final nutrition = Get.find<NutritionController>();
    _workers.add(ever(nutrition.day, (_) => _onDayMealsChanged()));
    unawaited(_loadLoggedDays());
  }

  Future<void> _onDayMealsChanged() async {
    final uid = Get.find<AuthController>().user?.uid;
    if (uid == null) return;
    if (_loggedDaysUid != uid) await _loadLoggedDays();
    _recordShownDay();
    _applyStats();
  }

  /// Overlays the day currently shown, which is live, on the loaded history.
  void _recordShownDay() {
    final nutrition = Get.find<NutritionController>();
    final shown = nutrition.day.value;
    final day = nutrition.selectedDate.value;
    if (shown.meals.isNotEmpty) {
      _loggedDays[day] = (
        meals: shown.meals.length,
        kcal: shown.totalCalories,
      );
    } else if (shown.id.isNotEmpty) {
      // No id means the day is still loading, not that it is empty.
      _loggedDays.remove(day);
    }
  }

  Future<void> _loadLoggedDays() async {
    final uid = Get.find<AuthController>().user?.uid;
    if (uid == null) return;
    final now = DateTime.now();
    final result = await _nutritionRepository.getIntakeBetween(
      uid,
      DateTime(now.year - 1, now.month, now.day),
      DateTime(now.year, now.month, now.day + 1),
    );
    result.fold(
      onSuccess: (intakes) {
        _loggedDays
          ..clear()
          ..addEntries([
            for (final i in intakes)
              if (i.meals.isNotEmpty)
                MapEntry(
                  DateTime(i.date.year, i.date.month, i.date.day),
                  (meals: i.meals.length, kcal: i.totalCalories),
                ),
          ]);
        _loggedDaysUid = uid;
        _mergeWeights({
          for (final i in intakes)
            if (i.weight > 0)
              DateTime(i.date.year, i.date.month, i.date.day): i.weight,
          // What this phone recorded wins.
          ...weightLog,
        });
        _applyStats();
      },
      onFailure: (failure) {
        if (kDebugMode) print('Error loading stats: ${failure.message}');
      },
    );
  }

  void _applyStats() {
    totalMealsLogged.value =
        _loggedDays.values.fold(0, (sum, d) => sum + d.meals);
    totalCaloriesConsumed.value =
        _loggedDays.values.fold(0.0, (sum, d) => sum + d.kcal);
    totalDaysTracked.value = _loggedDays.length;
    streakDays.value = currentStreak(_loggedDays.keys, DateTime.now());
    bestStreakDays.value = bestStreak(_loggedDays.keys);
  }

  Future<void> refreshStats() async {
    if (kDebugMode) {
      print('ProfileController: Manual stats refresh');
    }
    await _loadLoggedDays();
  }

  Future<void> _loadCachedData() async {
    try {
      final cachedWeight = storage.read('user_weight');
      if (cachedWeight != null) {
        currentWeight.value = cachedWeight.toDouble();
      }

      // Prefer the authoritative `session.*` keys written by
      // AuthController over the legacy `user_*` keys — the session keys
      // are kept in sync with every Firestore write, so they reflect
      // the most recent signed-in user's data even before AuthController
      // finishes restoring the FirebaseAuth session on cold start.
      final sessionName = storage.read('session.displayName');
      final sessionEmail = storage.read('session.email');
      final sessionPhoto = storage.read('session.photoURL');

      if (sessionName is String && sessionName.trim().isNotEmpty) {
        userName.value = sessionName;
      } else {
        final cachedName = storage.read('user_name');
        if (cachedName != null) userName.value = cachedName;
      }

      if (sessionEmail is String && sessionEmail.trim().isNotEmpty) {
        userEmail.value = sessionEmail;
      } else {
        final cachedEmail = storage.read('user_email');
        if (cachedEmail != null) userEmail.value = cachedEmail;
      }

      if (sessionPhoto is String && sessionPhoto.trim().isNotEmpty) {
        profileImageUrl.value = sessionPhoto;
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error loading cached data: $e');
      }
    }
  }

  /// Public wrapper so callers (e.g., AuthController after a fresh sign-up
  /// or sign-in) can force ProfileController to re-read the current user.
  Future<void> reloadUserProfile() => _loadUserProfile();

  /// Resets every in-memory user field to its blank/default value. Called
  /// by AuthController on sign-out so the next session doesn't see stale
  /// data from the previous account.
  void resetUserState() {
    userName.value = '';
    userEmail.value = '';
    userBio.value = '';
    profileImageUrl.value = '';
    currentWeight.value = 70.0;
    targetWeight.value = 65.0;
    height.value = 175.0;
    age.value = 25;
    gender.value = 'Male';
    activityLevelChoice.value = 'moderate';
    joinDate.value = DateTime.now();
    totalMealsLogged.value = 0;
    totalCaloriesConsumed.value = 0;
    streakDays.value = 0;
    totalDaysTracked.value = 0;
    profileCompleteness.value = 0;
    weightLog.clear();
    achievementUnlocks.clear();
    goalHitDays.clear();
    achievements.clear();
    _loggedDays.clear();
    _loggedDaysUid = null;
    _cachedProfile = null;
  }

  Future<void> _loadUserProfile() async {
    try {
      isLoading.value = true;
      final authController = Get.find<AuthController>();

      if (authController.user == null) {
        if (kDebugMode) {
          print('No authenticated user found');
        }
        return;
      }

      final user = authController.user!;

      await _extractUserAuthData(user);
      await _loadProfileFromRepo(user.uid);
      final activity = authController.userModel?.activityLevel ??
          storage.read('activity_level');
      if (activity is String) activityLevelChoice.value = activity;

      // Belt-and-suspenders: if after all that the displayed name is
      // still empty or the placeholder, but AuthController's cached
      // model has a real name, use it. Covers the race where the
      // Firestore profile-repo doc lags behind the user doc.
      if (userName.value.isEmpty || userName.value == 'Anonymous User') {
        final modelName =
            authController.userModel?.displayName?.trim() ?? '';
        if (modelName.isNotEmpty) {
          userName.value = modelName;
          storage.write('user_name', modelName);
        }
      }

    } catch (e) {
      if (kDebugMode) {
        print('Error loading profile: $e');
      }
      _showErrorSnackbar('Failed to load profile: ${e.toString()}');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _extractUserAuthData(user) async {
    try {
      // Prefer the AuthController's cached UserModel (set by signup /
      // _createUserDocument with the up-to-date name) over FirebaseAuth's
      // local user object, whose `displayName` can be stale right after
      // updateDisplayName until the auth stream re-emits.
      final auth = Get.find<AuthController>();
      final modelName = auth.userModel?.displayName?.trim() ?? '';
      final authName = (user.displayName as String?)?.trim() ?? '';
      final resolvedName = modelName.isNotEmpty
          ? modelName
          : (authName.isNotEmpty ? authName : '');
      if (resolvedName.isNotEmpty) {
        userName.value = resolvedName;
      } else {
        userName.value = 'Anonymous User';
      }

      userEmail.value =
          (auth.userModel?.email ?? user.email ?? '') as String;
      profileImageUrl.value =
          (auth.userModel?.photoURL ?? user.photoURL ?? '') as String;

      await storage.write('user_name', userName.value);
      await storage.write('user_email', userEmail.value);

      if (kDebugMode) {
        print(
            'User auth data extracted: name="${userName.value}" '
            '(model="$modelName" auth="$authName")');
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error extracting user data: $e');
      }
    }
  }

  Future<void> _loadProfileFromRepo(String uid) async {
    try {
      final result = await _userRepository.getUserProfile(uid);

      await result.fold(
        onSuccess: (profile) async {
          _cachedProfile = profile;
          _applyProfileToObservables(profile);
        },
        onFailure: (failure) async {
          // Any other failure, such as no connection, must not replace the
          // saved profile with defaults.
          if (failure is! NotFoundFailure) return;
          if (kDebugMode) {
            print('No profile found, creating default');
          }
          await _createDefaultProfile(uid);
        },
      );
    } catch (e) {
      if (kDebugMode) {
        print('Profile load error: $e');
      }
    }
  }

  /// The profile to build a change on. Fails when it can't be loaded, because
  /// saving a blank one would replace the real height, age and target.
  Future<UserProfile> _savedProfile(String uid) async {
    if (_cachedProfile == null) await _loadProfileFromRepo(uid);
    return _cachedProfile ??
        (throw Exception('Check your connection and try again.'));
  }

  void _applyProfileToObservables(UserProfile profile) {
    final profileName = profile.displayName?.trim() ?? '';
    if (profileName.isNotEmpty) {
      userName.value = profileName;
      storage.write('user_name', profileName);
    }
    if (profile.email.trim().isNotEmpty) {
      userEmail.value = profile.email;
    }
    if (profile.bio != null) userBio.value = profile.bio!;
    profileImageUrl.value =
        profile.profileImageUrl ?? profile.photoURL ?? '';
    currentWeight.value = profile.currentWeight;
    targetWeight.value = profile.targetWeight;
    height.value = profile.height;
    age.value = profile.age;
    gender.value = _genderToString(profile.gender);
    if (profile.joinDate != null) {
      joinDate.value = profile.joinDate!;
    }

    storage.write('user_weight', profile.currentWeight);
  }

  Future<void> _createDefaultProfile(String uid) async {
    try {
      final profile = UserProfile(
        id: uid,
        email: userEmail.value,
        displayName: userName.value,
        bio: '',
        joinDate: DateTime.now(),
      );

      final result = await _userRepository.createUserProfile(profile);

      if (result.isSuccess) {
        _cachedProfile = profile;
        if (kDebugMode) {
          print('Default profile created');
        }
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error creating default profile: $e');
      }
    }
  }

  void _setupReactiveListeners() {
    _workers.addAll([
      ever(currentWeight, (_) => _calculateProfileCompleteness()),
      // Recompute completeness whenever any user-fillable profile field
      // changes (covers edits coming from edit-profile sheet, image upload,
      // etc.). currentWeight is handled in its own worker above.
      ever<String>(userName, (_) => _calculateProfileCompleteness()),
      ever<String>(userBio, (_) => _calculateProfileCompleteness()),
      ever<String>(profileImageUrl, (_) => _calculateProfileCompleteness()),
      ever<double>(height, (_) => _calculateProfileCompleteness()),
      ever<double>(targetWeight, (_) => _calculateProfileCompleteness()),
      ever<int>(age, (_) => _calculateProfileCompleteness()),
      ever<String>(gender, (_) => _calculateProfileCompleteness()),
    ]);

    // Re-load the profile whenever AuthController's user model changes
    // (sign-in, sign-up, session restore). ProfileController is permanent
    // and runs onInit before the FirebaseAuth session has restored, so
    // without this listener the very first _loadUserProfile bails early
    // and the profile screen sticks on "Anonymous User".
    try {
      final auth = Get.find<AuthController>();
      _workers.add(
        ever<UserModel?>(auth.userModelRx, (model) async {
          if (model == null) return;
          final needsReload = userName.value.isEmpty ||
              userName.value == 'Anonymous User' ||
              userEmail.value.isEmpty;
          if (needsReload) {
            await reloadUserProfile();
          }
        }),
      );
      _workers.add(
        ever<User?>(auth.userRx, (user) async {
          if (user != null &&
              (userName.value.isEmpty ||
                  userName.value == 'Anonymous User')) {
            await reloadUserProfile();
          }
        }),
      );
    } catch (_) {}
  }

  Future<void> _saveWeightToRepo(double weight, [int retryCount = 0]) async {
    try {
      final authController = Get.find<AuthController>();
      final user = authController.user;
      if (user == null) return;

      final saved = await _savedProfile(user.uid);
      currentWeight.value = weight; // Loading the profile sets the old one.
      final updatedProfile = saved.copyWith(currentWeight: weight);

      final result = await _userRepository.updateUserProfile(updatedProfile);

      if (result.isSuccess) {
        _cachedProfile = updatedProfile;
        if (kDebugMode) {
          print('Weight synced via repo: ${weight}kg');
        }
      } else {
        throw Exception(result.failure.message);
      }
    } catch (e) {
      if (retryCount < 3) {
        if (kDebugMode) {
          print('Retrying weight save... (${retryCount + 1}/3)');
        }
        await Future.delayed(const Duration(seconds: 2));
        await _saveWeightToRepo(weight, retryCount + 1);
      } else {
        if (kDebugMode) {
          print('Failed to save weight: $e');
        }
      }
    }
  }

  Future<void> _loadUserStats() async {
    try {
      final authController = Get.find<AuthController>();
      final user = authController.user;
      if (user == null) return;

      _loadWeightHistory();
    } catch (e) {
      if (kDebugMode) {
        print('Error loading user stats: $e');
      }
    }
  }

  void _calculateProfileCompleteness() {
    // Weight each user-fillable profile field; sum of weights == 100.
    // A field is "complete" only when it differs from the seeded default
    // — otherwise users would start at 50% just from default values.
    int percent = 0;
    final missing = <String>[];

    final hasName =
        userName.value.trim().isNotEmpty && userName.value != 'Anonymous User';
    if (hasName) {
      percent += 15;
    } else {
      missing.add('Add your name');
    }

    if (userBio.value.trim().isNotEmpty) {
      percent += 10;
    } else {
      missing.add('Add a bio');
    }

    if (profileImageUrl.value.trim().isNotEmpty) {
      percent += 15;
    } else {
      missing.add('Upload a profile photo');
    }

    if (height.value > 0 && height.value != 175) {
      percent += 15;
    } else {
      missing.add('Set your height');
    }

    if (currentWeight.value > 0 && currentWeight.value != 70) {
      percent += 15;
    } else {
      missing.add('Set your current weight');
    }

    if (targetWeight.value > 0 && targetWeight.value != 65) {
      percent += 10;
    } else {
      missing.add('Set your target weight');
    }

    if (age.value > 0 && age.value != 25) {
      percent += 10;
    } else {
      missing.add('Set your age');
    }

    final g = gender.value;
    if (g == 'Male' || g == 'Female' || g == 'Other') {
      percent += 10;
    } else {
      missing.add('Set your gender');
    }

    final clamped = percent.clamp(0, 100);
    profileCompleteness.value = clamped / 100.0;
    missingProfileFields.assignAll(missing);

    if (kDebugMode) {
      print(
        'Profile completeness: ${(profileCompleteness.value * 100).toInt()}%'
        ' (missing: ${missing.length})',
      );
    }
  }

  Future<void> updateProfileImage() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 80,
      );

      if (image != null) {
        isUploadingImage.value = true;

        final authController = Get.find<AuthController>();
        if (authController.user == null) {
          throw Exception('User not authenticated');
        }

        final user = authController.user!;

        if (!CloudinaryService.instance.isConfigured) {
          say('Photo upload is not available right now.');
          return;
        }

        final downloadUrl = await CloudinaryService.instance.uploadImage(
          File(image.path),
          folder: 'profile_images',
          publicId: '${user.uid}_${DateTime.now().millisecondsSinceEpoch}',
        );

        if (downloadUrl == null) {
          throw Exception('Image upload failed');
        }

        // Same known Pigeon cast bug as Google sign-in: the call still
        // works server-side but throws on the Dart cast. Treat as
        // non-fatal — we persist the URL to Firestore right after.
        try {
          await user.updatePhotoURL(downloadUrl);
        } catch (e) {
          if (kDebugMode) {
            print('updatePhotoURL threw (ignored): $e');
          }
        }

        final updatedProfile = (await _savedProfile(user.uid)).copyWith(
          profileImageUrl: downloadUrl,
          photoURL: downloadUrl,
        );

        final result = await _userRepository.updateUserProfile(updatedProfile);
        if (result.isSuccess) {
          _cachedProfile = updatedProfile;
        }

        profileImageUrl.value = downloadUrl;
        _calculateProfileCompleteness();
        say('Photo updated');
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error updating profile image: $e');
      }
      _showErrorSnackbar('Failed to update profile image: ${e.toString()}');
    } finally {
      isUploadingImage.value = false;
    }
  }

  /// Returns whether it was saved. Says why when it wasn't.
  Future<bool> updateProfile({
    String? name,
    String? bio,
    double? currentWeight,
    double? targetWeight,
    double? userHeight,
    int? userAge,
    String? userGender,
    String? activity,
  }) async {
    try {
      isSaving.value = true;

      final validationError = _validateProfileData(
        name,
        bio,
        currentWeight,
        targetWeight,
        userHeight,
        userAge,
        userGender,
      );

      if (validationError != null) {
        throw Exception(validationError);
      }

      final authController = Get.find<AuthController>();
      if (authController.user == null) {
        throw Exception('User not authenticated');
      }

      final user = authController.user!;

      final updatedProfile = (await _savedProfile(user.uid)).copyWith(
        displayName: name?.trim(),
        bio: bio?.trim(),
        currentWeight: currentWeight,
        targetWeight: targetWeight,
        height: userHeight,
        age: userAge,
        gender: userGender != null ? _parseGender(userGender) : null,
      );

      final result = await _userRepository.updateUserProfile(updatedProfile);

      if (result.isFailure) throw Exception(result.failure.message);
      _cachedProfile = updatedProfile;
      if (activity != null) {
        activityLevelChoice.value = activity;
        await storage.write('activity_level', activity);
      }
      await authController.updateProfile(
        displayName: name?.trim(),
        activityLevel: activity,
      );

      await _updateLocalValues(
        name,
        bio,
        currentWeight,
        targetWeight,
        userHeight,
        userAge,
        userGender,
      );

      _calculateProfileCompleteness();

      return true;
    } catch (e) {
      if (kDebugMode) {
        print('Error updating profile: $e');
      }
      say('Could not save. ${e.toString().replaceFirst('Exception: ', '')}');
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  String? _validateProfileData(
    String? name,
    String? bio,
    double? currentWeight,
    double? targetWeight,
    double? userHeight,
    int? userAge,
    String? userGender,
  ) {
    // Only validate name when the caller is actually updating it.
    // An empty string means "leave the existing value alone" — same as null.
    if (name != null && name.trim().isNotEmpty && name.length > 50) {
      return 'Name must be less than 50 characters';
    }
    if (bio != null && bio.length > 500) {
      return 'Bio must be less than 500 characters';
    }
    if (currentWeight != null &&
        (currentWeight <= 0 || currentWeight > 1000)) {
      return 'Weight must be between 1 and 1000 kg';
    }
    if (targetWeight != null && (targetWeight <= 0 || targetWeight > 1000)) {
      return 'Target weight must be between 1 and 1000 kg';
    }
    if (userHeight != null && (userHeight <= 0 || userHeight > 300)) {
      return 'Height must be between 1 and 300 cm';
    }
    if (userAge != null && (userAge <= 0 || userAge > 150)) {
      return 'Age must be between 1 and 150 years';
    }
    return null;
  }

  Future<void> _updateLocalValues(
    String? name,
    String? bio,
    double? currentWeight,
    double? targetWeight,
    double? userHeight,
    int? userAge,
    String? userGender,
  ) async {
    if (name != null && name.trim().isNotEmpty) {
      userName.value = name.trim();
      await storage.write('user_name', userName.value);
    }

    if (bio != null) userBio.value = bio.trim();

    if (currentWeight != null && currentWeight > 0) {
      if (currentWeight != this.currentWeight.value) {
        await updateWeight(currentWeight);
      }
    }

    if (targetWeight != null && targetWeight > 0) {
      this.targetWeight.value = targetWeight;
    }
    if (userHeight != null && userHeight > 0) height.value = userHeight;
    if (userAge != null && userAge > 0) age.value = userAge;
    if (userGender != null && userGender.isNotEmpty) gender.value = userGender;
  }

  Future<void> exportUserData() async {
    try {
      isExporting.value = true;
      final authController = Get.find<AuthController>();
      final user = authController.user;
      if (user == null) {
        throw Exception('User not authenticated');
      }
      final exportData = await _collectExportData(user.uid);

      // Write to a temp file
      final dir = await getTemporaryDirectory();
      final filename =
          'nutricore-export-${DateTime.now().toIso8601String().split('T').first}.json';
      final file = File('${dir.path}/$filename');
      await file.writeAsString(
        const JsonEncoder.withIndent('  ').convert(exportData),
      );

      // Share via share_plus
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: 'NutriCore data export',
        ),
      );

      
    } catch (e) {
      _showErrorSnackbar('Failed to export data: ${e.toString()}');
    } finally {
      isExporting.value = false;
    }
  }

  Future<Map<String, dynamic>> _collectExportData(String uid) async {
    final data = <String, dynamic>{};

    data['profile'] = {
      'name': userName.value,
      'email': userEmail.value,
      'bio': userBio.value,
      'weight': currentWeight.value,
      'height': height.value,
      'age': age.value,
      'gender': gender.value,
    };

    data['statistics'] = {
      'totalMeals': totalMealsLogged.value,
      'totalCalories': totalCaloriesConsumed.value,
      'streakDays': streakDays.value,
      'totalDaysTracked': totalDaysTracked.value,
    };

    data['weightHistory'] = storage.read('weight_history') ?? [];

    final nutrition = Get.find<NutritionController>();
    data['goals'] = {
      'calories': nutrition.calorieGoal.value,
      'proteins': nutrition.proteinGoal.value,
      'carbs': nutrition.carbGoal.value,
      'fat': nutrition.fatGoal.value,
    };

    // Every logged day, with its meals.
    final days = await _nutritionRepository.getIntakeBetween(
      uid,
      DateTime(2000),
      DateTime.now().add(const Duration(days: 1)),
    );
    if (days.isFailure) throw Exception(days.failure.message);
    data['days'] = [
      for (final d in days.value) NutritionMapper.toModel(d).toMap(),
    ];

    data['exportedAt'] = DateTime.now().toIso8601String();

    return data;
  }

  Future<void> deleteAccount() async {
    try {
      isLoading.value = true;
      final authController = Get.find<AuthController>();

      if (authController.user == null) {
        throw Exception('User not authenticated');
      }

      final user = authController.user!;

      final reauthenticated = await _reauthenticateForDeletion(user);
      if (!reauthenticated) {
        isLoading.value = false;
        return;
      }

      await _deleteUserData(user.uid);

      await MealPhotoService.deleteAll();
      await ReminderService.to.cancelAll();
      await storage.erase();

      await user.delete();

      Get.offAll(() => const LoginPage());

      say('Your account and data are deleted');
    } catch (e) {
      if (kDebugMode) {
        print('Error deleting account: $e');
      }
      final wrong =
          e is FirebaseAuthException &&
          const {
            'wrong-password',
            'invalid-credential',
            'INVALID_LOGIN_CREDENTIALS',
          }.contains(e.code);
      say(
        wrong
            ? 'Wrong password. Nothing was deleted.'
            : 'Could not delete your account. Check your connection.',
      );
    } finally {
      isLoading.value = false;
    }
  }

  Future<String?> _showPasswordDialog() async {
    final passwordController = TextEditingController();
    final result = await Get.dialog<String>(
      AlertDialog(
        title: const Text('Confirm it is you'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Enter your password to delete your account.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Password',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: null),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Get.back(result: passwordController.text),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    passwordController.dispose();
    return result;
  }

  Future<bool> _reauthenticateForDeletion(User user) async {
    final providerIds = user.providerData.map((p) => p.providerId).toSet();
    final hasGoogle = providerIds.contains(GoogleAuthProvider.PROVIDER_ID);
    final hasPassword = providerIds.contains(EmailAuthProvider.PROVIDER_ID);

    if (hasPassword && user.email != null) {
      final password = await _showPasswordDialog();
      if (password == null) return false;
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: password,
      );
      await user.reauthenticateWithCredential(credential);
      return true;
    }

    if (hasGoogle) {
      final googleUser = await GoogleSignIn().signIn();
      if (googleUser == null) return false;
      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      try {
        await user.reauthenticateWithCredential(credential);
      } on TypeError {
        // Same plugin bug as Google sign-in: it succeeds, then fails while
        // decoding the answer. A refused credential is a FirebaseAuthException.
      }
      return true;
    }

    throw Exception('Unsupported sign-in method for account deletion');
  }

  Future<void> _deleteUserData(String uid) async {
    final results = await Future.wait([
      _nutritionRepository.clearAllMeals(uid),
      _preferencesRepository.deletePreferences(uid),
      _userRepository.deleteUserProfile(uid),
    ]);
    for (final result in results) {
      if (result.isFailure) {
        throw Exception(result.failure.message);
      }
    }
  }

  Future<void> signOut() async {
    try {
      // Clear per-user local caches before tearing down the auth session
      // so the next signed-in user doesn't see stale data bleed through.
      try {
        final allKeys = storage.getKeys();
        final toRemove = <String>[];
        for (final k in allKeys) {
          final ks = k.toString();
          if (ks.startsWith('search_cache:') ||
              ks.startsWith('barcode_cache:')) {
            toRemove.add(ks);
          }
        }
        for (final k in toRemove) {
          await storage.remove(k);
        }
        await storage.remove('recent_searches');
        await storage.remove('weight_history');
        await storage.remove(_achievementsStorageKey);
        await storage.remove(_goalHitDaysStorageKey);
      } catch (e) {
        if (kDebugMode) {
          print('Error clearing local caches during sign-out: $e');
        }
      }

      // Clear in-memory Rx state.
      achievementUnlocks.clear();
      goalHitDays.clear();
      weightLog.clear();
      achievements.clear();
      _loggedDays.clear();
      _loggedDaysUid = null;
      totalMealsLogged.value = 0;
      totalCaloriesConsumed.value = 0.0;
      streakDays.value = 0;
      totalDaysTracked.value = 0;

      final authController = Get.find<AuthController>();
      await authController.signOut();

      // The look of the app belongs to the phone, not the account.
      final keep = {
        for (final k in const ['theme_mode_v2', 'use_dynamic_color', 'seed_color'])
          if (storage.hasData(k)) k: storage.read(k),
      };
      await ReminderService.to.cancelAll();
      await storage.erase();
      for (final e in keep.entries) {
        await storage.write(e.key, e.value);
      }

      Get.offAll(() => const LoginPage());
    } catch (e) {
      if (kDebugMode) {
        print('Error signing out: $e');
      }
      _showErrorSnackbar('Failed to sign out: ${e.toString()}');
    }
  }

  void _showErrorSnackbar(String message) {
    say(message);
  }

  Gender _parseGender(String value) {
    switch (value.toLowerCase()) {
      case 'male':
        return Gender.male;
      case 'female':
        return Gender.female;
      default:
        return Gender.other;
    }
  }

  String _genderToString(Gender value) {
    switch (value) {
      case Gender.male:
        return 'Male';
      case Gender.female:
        return 'Female';
      case Gender.other:
        return 'Other';
    }
  }

  double get bmi {
    if (height.value > 0 && currentWeight.value > 0) {
      final heightInMeters = height.value / 100;
      return currentWeight.value / (heightInMeters * heightInMeters);
    }
    return 0.0;
  }

  String get bmiCategory {
    final bmiValue = bmi;
    if (bmiValue < 18.5) return 'Underweight';
    if (bmiValue < 25) return 'Normal';
    if (bmiValue < 30) return 'Overweight';
    return 'Obese';
  }


}
