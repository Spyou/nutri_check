import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/services/insights_service.dart';
import '../../controllers/nutrition_controller.dart';
import '../../controllers/profile_controller.dart';
import '../../widgets/ui.dart';

/// One useful sentence about today. Written by AI when available.
class DayTip extends StatefulWidget {
  const DayTip({super.key});

  @override
  State<DayTip> createState() => _DayTipState();
}

class _DayTipState extends State<DayTip> {
  final _food = Get.find<NutritionController>();
  late final Worker _worker;
  String? _ai;
  int _askedFor = -1;

  @override
  void initState() {
    super.initState();
    // Waits for logging to settle, so adding three foods asks once.
    _worker = debounce(
      _food.day,
      (_) => _ask(),
      time: const Duration(seconds: 3),
    );
    _ask();
  }

  @override
  void dispose() {
    _worker.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    final count = _food.meals.length;
    if (!mounted || !_food.isShowingToday || count == _askedFor) return;
    _askedFor = count;
    setState(() => _ai = null);
    if (count == 0) return;
    final day = _food.day.value;
    final now = DateTime.now();
    final text = await InsightsService.instance.dailyInsight(
      proteinGoalG: _food.proteinGoal.value,
      consumedKcal: day.totalCalories.round(),
      goalKcal: _food.dayGoal.round(),
      proteinG: day.totalProteins,
      carbsG: day.totalCarbs,
      fatG: day.totalFats,
      mealsToday: count,
      streakDays: Get.find<ProfileController>().streakDays.value,
      weekCalories: [
        for (var i = 6; i >= 0; i--)
          _food
                  .history[DateTime(now.year, now.month, now.day - i)]
                  ?.totalCalories ??
              0,
      ],
    );
    if (mounted && _askedFor == count) setState(() => _ai = text);
  }

  String? get _plain {
    if (_food.meals.isEmpty) return null; // The empty list already says it.
    final left = _food.proteinGoal.value - _food.day.value.totalProteins;
    return left > 0
        ? '${fmt(left)} g of protein to go. '
              'Paneer, dal, eggs or curd would help.'
        : 'You have reached your protein goal.';
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final text = _ai ?? _plain;
    if (text == null) return const SizedBox(height: 4);
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: AnimatedSwitcher(
        duration: motion(context, 250),
        child: Text(
          text,
          key: ValueKey(text),
          style: context.text.bodyMedium?.copyWith(color: context.muted),
        ),
      ),
    );
  });
}
