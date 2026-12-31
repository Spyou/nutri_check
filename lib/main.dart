import 'package:dynamic_color/dynamic_color.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import 'core/config/off_config.dart';
import 'core/services/theme_service.dart';
import 'firebase_options.dart';
import 'presentation/bindings/app_binding.dart';
import 'presentation/pages/splash_page.dart';
import 'presentation/services/reminder_service.dart';
import 'presentation/widgets/ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await dotenv.load();
  } catch (_) {
    // The app still works without it, only without AI features.
  }
  try {
    await GetStorage.init();
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    OpenFoodFactsConfig.initialize();
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    Get
      ..put(ThemeService(), permanent: true)
      ..put(ReminderService(), permanent: true);
    runApp(const MyApp());
  } catch (e, stack) {
    if (kDebugMode) print('Startup failed: $e\n$stack');
    runApp(const StartupErrorApp());
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Get.find<ThemeService>();
    return DynamicColorBuilder(
      builder: (phoneColors, _) {
        // After this frame, because observers can't be told during a build.
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => theme.wallpaper.value = phoneColors?.primary,
        );
        return Obx(
          () => GetMaterialApp(
            title: 'NutriCore',
            debugShowCheckedModeBanner: false,
            theme: theme.light,
            darkTheme: theme.dark,
            themeMode: theme.mode.value,
            initialBinding: AppBinding(),
            home: const SplashPage(),
            defaultTransition: Transition.cupertino,
            builder: (context, child) => AnnotatedRegion(
              value: _systemBars(context),
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.4,
                child: child!,
              ),
            ),
          ),
        );
      },
    );
  }

  /// Status and navigation bars follow the page.
  static SystemUiOverlayStyle _systemBars(BuildContext context) {
    final page = Theme.of(context).colorScheme.surface;
    final icons = Theme.of(context).brightness == Brightness.dark
        ? Brightness.light
        : Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: icons,
      systemNavigationBarColor: page,
      systemNavigationBarIconBrightness: icons,
    );
  }
}

class StartupErrorApp extends StatelessWidget {
  const StartupErrorApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeService.buildTheme(Brightness.light, ThemeService.leaf),
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'NutriCore could not start',
                  textAlign: TextAlign.center,
                  style: context.text.headlineMedium,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Close the app and open it again. Your meals are safe.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                const BigButton('Close', onTap: SystemNavigator.pop),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
