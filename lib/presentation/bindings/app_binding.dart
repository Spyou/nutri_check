import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';

import '../../core/services/food_lookup_service.dart';
import '../../core/services/meal_photo_service.dart';
import '../../data/datasources/firebase_datasource.dart';
import '../../data/repositories/nutrition_repository_impl.dart';
import '../../data/repositories/preferences_repository_impl.dart';
import '../../data/repositories/user_repository_impl.dart';
import '../../domain/repositories/nutrition_repository.dart';
import '../../domain/repositories/preferences_repository.dart';
import '../../domain/repositories/user_repository.dart';
import '../controllers/auth_controller.dart';
import '../controllers/nutrition_controller.dart';
import '../controllers/profile_controller.dart';
import '../services/user_service.dart';

class AppBinding extends Bindings {
  @override
  void dependencies() {
    final source = FirebaseDataSource(FirebaseFirestore.instance);
    Get
      ..put(UserService(), permanent: true)
      ..put(FoodLookupService(), permanent: true)
      ..put(MealPhotoService(), permanent: true)
      ..put<NutritionRepository>(
        NutritionRepositoryImpl(firebaseDataSource: source),
        permanent: true,
      )
      ..put<UserRepository>(
        UserRepositoryImpl(firebaseDataSource: source),
        permanent: true,
      )
      ..put<PreferencesRepository>(
        PreferencesRepositoryImpl(firebaseDataSource: source),
        permanent: true,
      )
      ..put(AuthController(), permanent: true)
      ..put(
        ProfileController(
          userRepository: Get.find(),
          nutritionRepository: Get.find(),
          preferencesRepository: Get.find(),
        ),
        permanent: true,
      )
      ..put(NutritionController(Get.find(), Get.find()), permanent: true);
  }
}
