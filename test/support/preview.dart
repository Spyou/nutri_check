import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:nutri_check/core/services/theme_service.dart';
import 'package:nutri_check/domain/entities/meal_entry.dart';
import 'package:nutri_check/presentation/pages/main_page.dart';

import 'fakes.dart';

/// The app with sample data and no account or database:
/// flutter run -t test/support/preview.dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load();
  await GetStorage.init();
  startWorld(
    before: (w) {
      for (var n = 0; n < 6; n++) {
        w.nutrition.put(daysAgo(n), [
          poha.toMeal(id: '$n-1', type: MealType.breakfast),
          rajma.toMeal(id: '$n-2', type: MealType.lunch, servings: 1 + n % 3),
        ], water: 4);
      }
    },
  );
  final theme = Get.find<ThemeService>();
  runApp(
    Obx(
      () => GetMaterialApp(
        theme: theme.light,
        darkTheme: theme.dark,
        themeMode: theme.mode.value,
        home: const MainPage(),
      ),
    ),
  );
}
