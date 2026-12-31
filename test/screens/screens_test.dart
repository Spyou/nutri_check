import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:nutri_check/core/services/theme_service.dart';
import 'package:nutri_check/domain/entities/meal_entry.dart';
import 'package:nutri_check/presentation/controllers/profile_controller.dart';
import 'package:nutri_check/presentation/pages/add/add_food_page.dart';
import 'package:nutri_check/presentation/pages/add/by_hand_page.dart';
import 'package:nutri_check/presentation/pages/add/check_food_page.dart';
import 'package:nutri_check/presentation/pages/add/quick_add_sheet.dart';
import 'package:nutri_check/presentation/pages/auth/login_page.dart';
import 'package:nutri_check/presentation/pages/auth/onboarding_page.dart';
import 'package:nutri_check/presentation/pages/auth/signup_page.dart';
import 'package:nutri_check/presentation/pages/main_page.dart';
import 'package:nutri_check/presentation/pages/today/day_details_page.dart';
import 'package:nutri_check/presentation/pages/you/about_page.dart';
import 'package:nutri_check/presentation/pages/you/account_page.dart';
import 'package:nutri_check/presentation/pages/you/achievements_page.dart';
import 'package:nutri_check/presentation/pages/you/appearance_page.dart';
import 'package:nutri_check/presentation/pages/you/body_page.dart';
import 'package:nutri_check/presentation/pages/you/export_page.dart';
import 'package:nutri_check/presentation/pages/you/goals_page.dart';
import 'package:nutri_check/presentation/pages/you/health_page.dart';
import 'package:nutri_check/presentation/pages/you/reminders_page.dart';
import 'package:nutri_check/presentation/pages/you/you_page.dart';

import '../support/fakes.dart';

/// Set SHOTS to a folder to also save a picture of every screen.
final _shots = Platform.environment['SHOTS'];
final _frame = GlobalKey();

void _fill(World w) {
  final t = DateTime.now();
  MealEntry m(int ago, int i, food, MealType type, int h, [double s = 1]) =>
      food.toMeal(
        id: '$ago-$i',
        type: type,
        servings: s,
        timestamp: DateTime(t.year, t.month, t.day - ago, h, 40),
      );
  w.nutrition.put(daysAgo(0), [
    m(0, 1, poha, MealType.breakfast, 8),
    m(0, 2, rajma, MealType.lunch, 13, 1.5),
    m(0, 3, biscuits, MealType.snack, 17),
  ], water: 6);
  for (final n in [1, 2, 3, 5, 6, 9, 10, 16, 17, 24]) {
    w.nutrition.put(daysAgo(n), [
      m(n, 1, poha, MealType.breakfast, 8, 1 + n % 3),
      m(n, 2, rajma, MealType.dinner, 20, 2 + n % 2),
    ]);
  }
}

Future<World> _start(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  bool dark = false,
  double text = 1,
  bool filled = true,
}) async {
  tester.view
    ..physicalSize = size * 2
    ..devicePixelRatio = 2
    ..padding = const FakeViewPadding(top: 56, bottom: 32);
  addTearDown(tester.view.reset);
  final w = startWorld(before: filled ? _fill : null);
  addTearDown(Get.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _frame,
      child: GetMaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeService.buildTheme(
          dark ? Brightness.dark : Brightness.light,
          ThemeService.leaf,
        ),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(text)),
          child: child!,
        ),
        home: const MainPage(),
      ),
    ),
  );
  await _rest(tester);
  final p = Get.find<ProfileController>();
  if (filled) {
    p.weightLog.assignAll({
      daysAgo(40): 73.4,
      daysAgo(28): 72.6,
      daysAgo(14): 72.9,
      daysAgo(7): 71.8,
      daysAgo(0): 71,
    });
    p.healthConnected.value = true;
    p.healthAvailable.value = true;
    p.healthStepsToday.value = 6420;
    p.healthActiveCaloriesToday.value = 210;
  }
  await _rest(tester);
  return w;
}

/// Lets fake loading, page moves and animations finish.
Future<void> _rest(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  if (_shots == null) return;
  final box =
      _frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await box.toImage(pixelRatio: 1.5);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

final _pages = <String, Widget Function()>{
  'add': () => const AddFoodPage(),
  'by_hand': () => const ByHandPage(name: 'Dal'),
  'check': () => const CheckFoodPage(food: biscuits, note: 'One serving.'),
  'day': () => const DayDetailsPage(),
  'you': () => const Scaffold(body: YouPage()),
  'goals': () => const GoalsPage(),
  'body': () => const BodyPage(),
  'reminders': () => const RemindersPage(),
  'health': () => const HealthPage(),
  'achievements': () => const AchievementsPage(),
  'appearance': () => const AppearancePage(),
  'export': () => const ExportPage(),
  'account': () => const AccountPage(),
  'delete': () => const DeleteAccountPage(),
  'about': () => const AboutPage(),
  'login': () => const LoginPage(),
  'signup': () => const SignupPage(),
  'setup': () => const OnboardingPage(),
};

void main() {
  setUpAll(() async {
    await fakeStorage();
    final fonts = {
      'Figtree': 'assets/fonts/Figtree.ttf',
      'MaterialIcons':
          '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
          'material_fonts/MaterialIcons-Regular.otf',
    };
    for (final e in fonts.entries) {
      final bytes = File(e.value).readAsBytesSync();
      await (FontLoader(
        e.key,
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
  });

  // A layout that doesn't fit throws, so opening each page is the check.
  for (final (kind, size, dark, text) in [
    ('phone', const Size(390, 844), false, 1.0),
    ('small', const Size(360, 640), true, 1.4),
  ]) {
    testWidgets('every page fits, $kind', (tester) async {
      await _start(tester, size: size, dark: dark, text: text);
      await _shot(tester, '${kind}_today');
      await tester.tap(find.text('Progress'));
      await _rest(tester);
      await _shot(tester, '${kind}_progress');
      await tester.drag(find.byType(ListView).last, const Offset(0, -600));
      await _rest(tester);
      await _shot(tester, '${kind}_progress2');
      for (final e in _pages.entries) {
        Get.to<void>(e.value);
        await _rest(tester);
        await _shot(tester, '${kind}_${e.key}');
        expect(tester.takeException(), null, reason: e.key);
        Get.back<void>();
        await _rest(tester);
      }
      QuickAddSheet.open(tester.element(find.byType(MainPage)), biscuits);
      await _rest(tester);
      await _shot(tester, '${kind}_sheet');
      await tester.tap(find.text('Use grams'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 520);
      await _rest(tester);
      await _shot(tester, '${kind}_sheet_grams');
      expect(tester.takeException(), null, reason: 'quick add sheet');
    });
  }

  testWidgets('an empty log explains itself', (tester) async {
    await _start(tester, filled: false);
    expect(find.textContaining('Tap + to add'), findsOneWidget);
    await _shot(tester, 'empty_today');
    await tester.tap(find.text('Progress'));
    await _rest(tester);
    expect(find.text('No average yet'), findsOneWidget);
    await _shot(tester, 'empty_progress');
  });

  testWidgets('quick add, undo, edit and delete', (tester) async {
    final w = await _start(tester);
    await tester.tap(find.byIcon(Icons.add_rounded).last);
    await _rest(tester);
    await tester.scrollUntilVisible(
      find.bySemanticsLabel('Add Rajma chawal'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.bySemanticsLabel('Add Rajma chawal'));
    await _rest(tester);
    double servings() => w.log.meals.fold(0, (s, m) => s + m.servings);
    expect(servings(), 3.5, reason: 'nothing is saved before Add');
    await _shot(tester, 'quick_add');
    await tester.tap(find.bySemanticsLabel('More'));
    await tester.tap(find.text('Dinner'));
    await _rest(tester);
    await tester.tap(find.text('Add to dinner'));
    await _rest(tester);
    expect(servings(), 5);
    expect(w.log.meals.last.type, MealType.dinner);
    await _shot(tester, 'added');
    await tester.tap(find.text('Undo'));
    await _rest(tester);
    expect(servings(), 3.5);

    await tester.ensureVisible(find.text('Poha'));
    await tester.tap(find.text('Poha'));
    await _rest(tester);
    expect(find.text('Edit meal'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('More'));
    await _rest(tester);
    await tester.tap(find.text('Save'));
    await _rest(tester);
    expect(w.log.meals.first.calories, 465);
    await _shot(tester, 'edited');
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('search finds products and saves one', (tester) async {
    final w = await _start(tester);
    await tester.tap(find.byIcon(Icons.add_rounded).last);
    await _rest(tester);
    await tester.enterText(find.byType(TextField), 'glucose');
    await _rest(tester);
    expect(find.text(biscuits.name), findsOneWidget);
    await _shot(tester, 'search');
    await tester.tap(find.text(biscuits.name));
    await _rest(tester);
    await tester.tap(find.text('Dinner'));
    await tester.tap(find.text('Use grams'));
    await _rest(tester);
    await tester.enterText(find.byType(TextField).first, '56');
    await _rest(tester);
    await _shot(tester, 'check_grams');
    await tester.tap(find.text('Save'));
    await _rest(tester);
    final added = w.log.meals.last;
    expect((added.type, added.calories), (MealType.dinner, 250));
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('first-time setup ends with a goal', (tester) async {
    final w = await _start(tester, filled: false);
    Get.to<void>(() => const OnboardingPage());
    await _rest(tester);
    Future<void> next() async {
      await tester.tap(find.text('Continue'));
      await _rest(tester);
    }

    await next();
    await next(); // Refused: nothing filled in yet.
    expect(find.text('A bit about you'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '25');
    await tester.tap(find.text('Male'));
    await next();
    for (final (i, v) in ['175', '70', '65'].indexed) {
      await tester.enterText(find.byType(TextField).at(i), v);
    }
    await next();
    await tester.tap(find.text('Moderate'));
    await next();
    expect(find.text('2,590'), findsOneWidget);
    await _shot(tester, 'setup5');
    await tester.tap(find.text('Get started'));
    await _rest(tester);
    expect(w.preferences.saved.calorieGoal, 2590);
    expect(find.byType(MainPage), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });
}
