import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/nutrition_controller.dart';
import '../widgets/ui.dart';
import 'add/add_food_page.dart';
import 'progress/progress_page.dart';
import 'today/today_page.dart';
import 'you/you_page.dart';

/// Home, Progress and You, with one button to add food.
class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  static const _tabs = [
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.bar_chart_outlined, Icons.bar_chart_rounded, 'Progress'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'You'),
  ];
  static const _pages = [TodayPage(), ProgressPage(), YouPage()];

  int _tab = 0;

  /// Tabs are built on first visit, so Progress doesn't ask for its AI
  /// summary before anyone looks at it.
  final _seen = {0};

  void _open(int tab) {
    // Tapping Home again goes back to today from another day.
    if (tab == 0 && _tab == 0) {
      Get.find<NutritionController>().showDate(DateTime.now());
    }
    setState(() {
      _tab = tab;
      _seen.add(tab);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBody: true,
    body: IndexedStack(
      index: _tab,
      children: [
        for (final (i, page) in _pages.indexed)
          _seen.contains(i) ? page : const SizedBox(),
      ],
    ),
    bottomNavigationBar: _bar(context),
  );

  Widget _bar(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      // Content fades out behind the bar instead of being cut off.
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, .45],
          colors: [c.surface.withValues(alpha: 0), c.surface],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  height: 64,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: context.fill,
                    borderRadius: BorderRadius.circular(32),
                  ),
                  child: Row(
                    children: [
                      for (final (i, t) in _tabs.indexed)
                        Expanded(child: _item(context, i, t)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              RoundButton(
                Icons.add_rounded,
                label: 'Add food',
                size: 64,
                color: c.onPrimary,
                background: c.primary,
                onTap: AddFoodPage.open,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _item(BuildContext context, int i, (IconData, IconData, String) tab) {
    final on = _tab == i;
    final color = on ? context.colors.onSurface : context.muted;
    return MergeSemantics(
      child: Semantics(
        selected: on,
        child: Pressable(
          onTap: () => _open(i),
          child: AnimatedContainer(
            duration: motion(context, 200),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              color: on ? context.raised : context.raised.withValues(alpha: 0),
              borderRadius: BorderRadius.circular(26),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(on ? tab.$2 : tab.$1, size: 23, color: color),
                Flexible(
                  child: FittedBox(
                    child: Text(
                      tab.$3,
                      style: context.text.labelSmall?.copyWith(
                        fontSize: 12,
                        color: color,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
