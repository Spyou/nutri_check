import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../domain/entities/food.dart';
import '../../../domain/entities/meal_entry.dart';
import '../../controllers/nutrition_controller.dart';
import '../../widgets/ui.dart';
import 'portion_picker.dart';

MealType mealTypeNow() => switch (DateTime.now().hour) {
  < 11 => MealType.breakfast,
  < 16 => MealType.lunch,
  < 19 => MealType.snack,
  _ => MealType.dinner,
};

/// Asks how much and which meal, then adds the food.
class QuickAddSheet extends StatefulWidget {
  const QuickAddSheet(this.food, {super.key});

  final Food food;

  static void open(BuildContext context, Food food) {
    FocusScope.of(context).unfocus();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => QuickAddSheet(food),
    );
  }

  @override
  State<QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends State<QuickAddSheet> {
  double _servings = 1;
  MealType _type = mealTypeNow();

  void _add() {
    Navigator.of(context).popUntil((route) => route.isFirst);
    Get.find<NutritionController>().addFood(
      widget.food,
      _type,
      servings: _servings,
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.food;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        // Above the keyboard, or the phone's own bar when there is none.
        20 +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              FoodImage(f.imageUrl),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      f.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleMedium,
                    ),
                    Text(
                      '${fmt(f.calories * _servings)} calories'
                      '${f.grams == null ? '' : ', ${fmt(f.grams! * _servings)} g'}',
                      style: context.text.bodyMedium?.copyWith(
                        color: context.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Macros(
            proteins: f.proteins * _servings,
            carbs: f.carbs * _servings,
            fat: f.fat * _servings,
          ),
          const SizedBox(height: 18),
          PortionPicker(
            grams: f.grams,
            servings: _servings,
            onChanged: (s) => setState(() => _servings = s),
          ),
          const SizedBox(height: 16),
          Segments(
            options: {for (final t in MealType.values) t: t.label},
            value: _type,
            onChanged: (t) => setState(() => _type = t),
          ),
          const SizedBox(height: 20),
          BigButton(
            'Add to ${_type.label.toLowerCase()}',
            onTap: _servings > 0 ? _add : null,
          ),
        ],
      ),
    );
  }
}
