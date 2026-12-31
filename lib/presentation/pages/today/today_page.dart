import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../domain/entities/food.dart';
import '../../../domain/entities/meal_entry.dart';
import '../../controllers/nutrition_controller.dart';
import '../../controllers/profile_controller.dart';
import '../../widgets/ui.dart';
import '../add/check_food_page.dart';
import '../auth/onboarding_page.dart';
import '../you/health_page.dart';
import 'day_details_page.dart';
import 'day_tip.dart';

String dayName(DateTime d) {
  final now = DateTime.now();
  final today = dateOnly(now);
  if (d == today) return 'Today';
  if (d == DateTime(now.year, now.month, now.day - 1)) return 'Yesterday';
  final sameWeek = today.difference(d).inDays < 7;
  return DateFormat(sameWeek ? 'EEEE' : 'd MMMM').format(d);
}

class TodayPage extends GetView<NutritionController> {
  const TodayPage({super.key});

  Future<void> _refresh() => Future.wait([
    controller.reload(),
    Get.find<ProfileController>().refreshHealthData(),
  ]);

  Future<void> _pickDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: controller.selectedDate.value,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) controller.showDate(picked);
  }

  @override
  Widget build(BuildContext context) {
    final profile = Get.find<ProfileController>();
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: Obx(() {
          final day = controller.day.value;
          final date = controller.selectedDate.value;
          final goal = controller.dayGoal;
          final eaten = day.totalCalories;
          final left = goal - eaten;
          final meals = [...day.meals]
            ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
          return ListView(
            padding: EdgeInsets.fromLTRB(20, 14, 20, context.tabBottom),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Pressable(
                  onTap: () => _pickDate(context),
                  label: '${dayName(date)}. Pick another day',
                  child: ExcludeSemantics(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          dayName(date),
                          style: context.text.headlineMedium,
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: context.muted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _WeekStrip(selected: date, onPick: controller.showDate),
              const SizedBox(height: 22),
              TweenAnimationBuilder<double>(
                tween: Tween(end: left.abs()),
                duration: motion(context, 500),
                curve: Curves.easeOutCubic,
                builder: (_, n, _) => FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    fmt(n),
                    style: context.text.displayLarge,
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      left < 0 ? 'calories over' : 'calories left',
                      style: _quiet(context),
                    ),
                  ),
                  Text('${fmt(eaten)} of ${fmt(goal)}', style: _quiet(context)),
                ],
              ),
              const SizedBox(height: 18),
              _DayBar(meals: meals, goal: goal),
              const SizedBox(height: 22),
              Pressable(
                onTap: () => Get.to<void>(() => const DayDetailsPage()),
                child: Macros(
                  proteins: day.totalProteins,
                  carbs: day.totalCarbs,
                  fat: day.totalFats,
                  goals: (
                    controller.proteinGoal.value,
                    controller.carbGoal.value,
                    controller.fatGoal.value,
                  ),
                ),
              ),
              if (controller.isShowingToday) const DayTip(),
              if (profile.userEmail.isNotEmpty &&
                  profile.profileCompleteness.value < .5)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => Get.to<void>(() => const OnboardingPage()),
                    child: const Text('Finish your profile for a better goal'),
                  ),
                ),
              SectionTitle(
                'Meals',
                trailing: IconButton(
                  onPressed: () => _options(context),
                  tooltip: 'Meal options',
                  icon: const Icon(Icons.more_horiz_rounded),
                ),
              ),
              if (meals.isEmpty) _empty(context),
              for (final (i, m) in meals.indexed)
                MealRow(m, key: ValueKey(m.id), line: i < meals.length - 1),
              const SizedBox(height: 14),
              Divider(height: 1, color: context.colors.outlineVariant),
              _water(context, day.waterIntake.round()),
              if (controller.isShowingToday && profile.healthConnected.value)
                ListRow(
                  title: profile.healthStepsToday.value == 1
                      ? '1 step'
                      : '${fmt(profile.healthStepsToday.value)} steps',
                  subtitle: profile.healthActiveCaloriesToday.value < 1
                      ? 'From Health Connect'
                      : '${fmt(profile.healthActiveCaloriesToday.value)} '
                            'calories burned, added to your goal',
                  leading: const IconTile(Icons.directions_walk_rounded),
                  line: false,
                  onTap: () => Get.to<void>(() => const HealthPage()),
                ),
            ],
          );
        }),
      ),
    );
  }

  TextStyle? _quiet(BuildContext context) =>
      context.text.bodyMedium?.copyWith(color: context.muted);

  DateTime get _dayBefore {
    final d = controller.selectedDate.value;
    return DateTime(d.year, d.month, d.day - 1);
  }

  Widget _empty(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 22),
    child: Column(
      children: [
        Text(
          controller.isShowingToday
              ? 'Nothing yet. Tap + to add your first meal.'
              : 'No meals on this day.',
          textAlign: TextAlign.center,
          style: _quiet(context),
        ),
        if (controller.history[_dayBefore]?.meals.isNotEmpty ?? false)
          TextButton(
            onPressed: controller.copyPreviousDay,
            child: Text(
              'Copy ${controller.isShowingToday ? 'yesterday' : dayName(_dayBefore)}',
            ),
          ),
      ],
    ),
  );

  Widget _water(BuildContext context, int glasses) => ListRow(
    title: 'Water',
    subtitle: '$glasses of ${fmt(controller.waterGoal.value)} glasses',
    leading: const IconTile(Icons.water_drop_outlined, color: fatColor),
    line: controller.isShowingToday &&
        Get.find<ProfileController>().healthConnected.value,
    trailing: Row(
      children: [
        RoundButton(
          Icons.remove_rounded,
          label: 'Remove a glass',
          onTap: glasses <= 0 ? null : () => controller.changeWater(-1),
        ),
        const SizedBox(width: 10),
        RoundButton(
          Icons.add_rounded,
          label: 'Add a glass',
          onTap: glasses >= 20 ? null : () => controller.changeWater(1),
        ),
      ],
    ),
  );

  void _options(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LinkRow(
              'Copy the day before',
              'Adds those meals to this day',
              onTap: () {
                Navigator.pop(sheet);
                controller.copyPreviousDay();
              },
            ),
            ListRow(
              title: 'Clear this day',
              subtitle: 'Removes every meal on this day',
              line: false,
              onTap: () {
                Navigator.pop(sheet);
                if (controller.meals.isNotEmpty) controller.clearDay();
              },
            ),
          ],
        ),
      ),
    ),
  );
}

class MealRow extends StatelessWidget {
  const MealRow(this.meal, {super.key, this.line = true});

  final MealEntry meal;
  final bool line;

  @override
  Widget build(BuildContext context) {
    final servings = meal.servings == 1
        ? ''
        : ', ${fmt1(meal.servings)} servings';
    final time = DateFormat.jm().format(meal.timestamp);
    return ListRow(
      title: meal.name,
      subtitle: '${meal.type.label}, $time$servings',
      leading: FoodImage(meal.imageUrl),
      line: line,
      trailing: Text(fmt(meal.calories), style: context.text.titleMedium),
      onTap: () => Get.to<void>(
        () => CheckFoodPage(food: Food.fromMeal(meal), editing: meal),
      ),
    );
  }
}

/// Seven days to jump between, ending today, or on an older picked day.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.selected, required this.onPick});

  final DateTime selected;
  final ValueChanged<DateTime> onPick;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month, now.day - 6);
    final end = selected.isBefore(first) ? selected : now;
    return Row(
      children: [
        for (var i = 6; i >= 0; i--)
          Expanded(
            child: _day(context, DateTime(end.year, end.month, end.day - i)),
          ),
      ],
    );
  }

  Widget _day(BuildContext context, DateTime d) {
    final on = d == selected;
    final c = context.colors;
    return Semantics(
      selected: on,
      child: Pressable(
        onTap: () => onPick(d),
        label: DateFormat('EEEE d MMMM').format(d),
        child: ExcludeSemantics(
          child: SizedBox(
            height: 62,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  DateFormat('EEEEE').format(d),
                  style: context.text.labelSmall?.copyWith(
                    fontWeight: FontWeight.w500,
                    color: on ? c.onSurface : null,
                  ),
                ),
                const SizedBox(height: 4),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: on ? c.onSurface : c.surface,
                    shape: BoxShape.circle,
                  ),
                  child: FittedBox(
                    child: Text(
                      '${d.day}',
                      style: context.text.labelMedium?.copyWith(
                        color: on ? c.surface : c.onSurface,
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

/// The day's calorie goal as one bar. Each meal is a piece of it.
class _DayBar extends StatelessWidget {
  const _DayBar({required this.meals, required this.goal});

  final List<MealEntry> meals;
  final double goal;

  @override
  Widget build(BuildContext context) {
    final eaten = meals.fold(0.0, (sum, m) => sum + m.calories);
    final full = eaten > goal ? eaten : goal;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 16,
          color: context.fill,
          child: LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                for (final m in meals)
                  TweenAnimationBuilder<double>(
                    key: ValueKey(m.id),
                    tween: Tween(
                      begin: 0,
                      end: full <= 0 ? 0 : box.maxWidth * m.calories / full,
                    ),
                    duration: motion(context, 600),
                    curve: Curves.easeOutCubic,
                    builder: (context, w, _) => Container(
                      width: w,
                      decoration: BoxDecoration(
                        color: context.colors.primary,
                        border: Border(
                          right: BorderSide(
                            color: context.colors.surface,
                            width: w > 3 ? 3 : 0,
                          ),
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
