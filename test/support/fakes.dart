import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:nutri_check/core/errors/failures.dart';
import 'package:nutri_check/core/services/food_lookup_service.dart';
import 'package:nutri_check/core/services/meal_photo_service.dart';
import 'package:nutri_check/core/services/theme_service.dart';
import 'package:nutri_check/core/utils/result.dart';
import 'package:nutri_check/data/models/user_model.dart';
import 'package:nutri_check/domain/entities/daily_intake.dart';
import 'package:nutri_check/domain/entities/food.dart';
import 'package:nutri_check/domain/entities/meal_entry.dart';
import 'package:nutri_check/domain/entities/user_profile.dart';
import 'package:nutri_check/domain/repositories/nutrition_repository.dart';
import 'package:nutri_check/domain/repositories/preferences_repository.dart';
import 'package:nutri_check/domain/repositories/user_repository.dart';
import 'package:nutri_check/presentation/controllers/auth_controller.dart';
import 'package:nutri_check/presentation/controllers/nutrition_controller.dart';
import 'package:nutri_check/presentation/controllers/profile_controller.dart';
import 'package:nutri_check/presentation/services/reminder_service.dart';

DateTime daysAgo(int n) {
  final t = DateTime.now();
  return DateTime(t.year, t.month, t.day - n);
}

const poha = Food(
  name: 'Poha',
  calories: 310,
  proteins: 8,
  carbs: 48,
  fat: 10,
  fiber: 4,
  sugar: 5,
  sodium: 480,
  grams: 220,
);
const rajma = Food(
  name: 'Rajma chawal',
  calories: 480,
  proteins: 17,
  carbs: 78,
  fat: 10,
  grams: 380,
);
const biscuits = Food(
  name: 'Glucose biscuits with a rather long product name',
  calories: 125,
  proteins: 2,
  carbs: 21,
  fat: 4,
  grams: 28,
  barcode: '8901719110108',
  category: 'Sweets',
  nutriScore: 'E',
  nova: 4,
  ingredients: 'Wheat flour, sugar, palm oil, milk solids',
);

class FakeUser extends Fake implements User {
  FakeUser(this.uid);
  @override
  final String uid;
  @override
  String? get email => 'you@example.com';
  @override
  String? get displayName => 'Rohan';
  @override
  String? get photoURL => null;
  @override
  UserMetadata get metadata => UserMetadata(0, 0);
}

class FakeAuth extends GetxController with Mock implements AuthController {
  FakeAuth({bool signedIn = true})
    : userRx = Rx<User?>(signedIn ? FakeUser('u1') : null);
  @override
  final Rx<User?> userRx;
  @override
  final Rx<UserModel?> userModelRx = Rx<UserModel?>(null);
  @override
  final RxBool isLoading = false.obs;
  @override
  User? get user => userRx.value;
  @override
  UserModel? get userModel => userModelRx.value;
}

/// Anything not needed by a test quietly does nothing.
mixin Mock {
  @override
  dynamic noSuchMethod(Invocation i) => Future<void>.value();
}

class FakeNutrition extends Fake implements NutritionRepository {
  final days = <DateTime, DailyIntake>{};
  final _watch = StreamController<DateTime>.broadcast();
  bool fail = false;

  void put(DateTime date, List<MealEntry> meals, {double water = 0}) =>
      days[date] = DailyIntake(
        id: 'd$date',
        userId: 'u1',
        date: date,
        meals: meals,
        waterIntake: water,
      );

  DailyIntake _of(DateTime d) =>
      days[d] ?? DailyIntake(id: 'd$d', userId: 'u1', date: d);

  @override
  Stream<DailyIntake> watchDailyIntake(String userId, DateTime date) async* {
    yield _of(date);
    yield* _watch.stream.where((d) => d == date).map(_of);
  }

  @override
  Future<Result<DailyIntake>> getDailyIntake(String u, DateTime d) async =>
      Result.success(_of(d));

  @override
  Future<Result<List<DailyIntake>>> getIntakeBetween(
    String userId,
    DateTime start,
    DateTime end,
  ) async => Result.success([
    for (final e in days.entries)
      if (!e.key.isBefore(start) && e.key.isBefore(end)) e.value,
  ]);

  @override
  Future<Result<DailyIntake>> editDay(
    String userId,
    DateTime date,
    DailyIntake Function(DailyIntake) change,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 5));
    if (fail) return const Result.failure(NetworkFailure());
    final before = _of(date);
    days[date] = change(before);
    _watch.add(date);
    return Result.success(before);
  }
}

class FakePreferences extends Fake implements PreferencesRepository {
  UserPreferences saved = const UserPreferences(calorieGoal: 2310);
  @override
  Future<Result<UserPreferences>> getPreferences(String uid) async =>
      Result.success(saved);
  @override
  Future<Result<void>> updateGoals(
    String uid, {
    double? calorieGoal,
    double? proteinGoal,
    double? carbGoal,
    double? fatGoal,
    double? waterGoal,
    int? stepsGoal,
  }) async {
    saved = saved.copyWith(calorieGoal: calorieGoal, proteinGoal: proteinGoal);
    return const Result.success(null);
  }
}

class FakeUsers extends Fake implements UserRepository {
  UserProfile profile = UserProfile(
    id: 'u1',
    email: 'you@example.com',
    displayName: 'Rohan',
    currentWeight: 71,
    height: 176,
    age: 27,
  );
  bool offline = false;
  @override
  Future<Result<UserProfile>> getUserProfile(String uid) async => offline
      ? const Result.failure(ServerFailure(message: 'offline'))
      : Result.success(profile);
  @override
  Future<Result<void>> updateUserProfile(UserProfile p) async {
    profile = p;
    return const Result.success(null);
  }
}

class FakeLookup extends Fake implements FoodLookupService {
  @override
  Future<Food?> byBarcode(String code) async =>
      code == biscuits.barcode ? biscuits : null;
  @override
  Future<({List<Food> foods, bool more})> search(
    String query, {
    int page = 1,
    int size = 50,
    bool india = true,
  }) async => (foods: const [biscuits], more: false);
}

class World {
  final nutrition = FakeNutrition();
  final preferences = FakePreferences();
  final users = FakeUsers();
  late final FakeAuth auth;
  late final NutritionController log;
}

/// Points storage at an empty folder. Call once per test file.
Future<void> fakeStorage() async {
  final dir = Directory.systemTemp.createTempSync('nutricore_test');
  addTearDown(() {});
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => dir.path,
      );
  await GetStorage.init();
}

/// The real controllers on top of in-memory data.
World startWorld({bool signedIn = true, void Function(World)? before}) {
  final w = World()..auth = FakeAuth(signedIn: signedIn);
  before?.call(w);
  Get
    ..put(ThemeService())
    ..put(ReminderService())
    ..put<FoodLookupService>(FakeLookup())
    ..put(MealPhotoService())
    ..put<AuthController>(w.auth)
    ..put(
      ProfileController(
        userRepository: w.users,
        nutritionRepository: w.nutrition,
        preferencesRepository: w.preferences,
      ),
    );
  w.log = Get.put(NutritionController(w.nutrition, w.preferences));
  return w;
}
