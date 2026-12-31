import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../domain/entities/meal_entry.dart';
import '../../controllers/nutrition_controller.dart';
import '../../widgets/ui.dart';
import '../you/goals_page.dart';
import 'today_page.dart';

/// Every nutrient of the selected day.
class DayDetailsPage extends GetView<NutritionController> {
  const DayDetailsPage({super.key});

  @override
  Widget build(BuildContext context) => Obx(() {
    final day = controller.day.value;
    double sum(double Function(MealEntry) of) =>
        day.meals.fold(0, (total, m) => total + of(m));
    String part(double value, double goal) => '${fmt(value)} of ${fmt(goal)} g';
    return AppPage(
      title: '${dayName(controller.selectedDate.value)} in full',
      children: [
        ValueRow(
          'Calories',
          '${fmt(day.totalCalories)} of ${fmt(controller.dayGoal)}',
        ),
        ValueRow(
          'Protein',
          part(day.totalProteins, controller.proteinGoal.value),
        ),
        ValueRow('Carbs', part(day.totalCarbs, controller.carbGoal.value)),
        ValueRow('Fat', part(day.totalFats, controller.fatGoal.value)),
        ValueRow('Fibre', '${fmt1(sum((m) => m.fiber))} g'),
        ValueRow('Sugar', '${fmt1(sum((m) => m.sugar))} g'),
        ValueRow('Sodium', '${fmt(sum((m) => m.sodium))} mg'),
        const SizedBox(height: 16),
        Text(
          'Fibre, sugar and sodium depend on what each food lists.',
          style: context.text.bodySmall,
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => Get.to<void>(() => const GoalsPage()),
            child: const Text('Change goals'),
          ),
        ),
      ],
    );
  });
}
