import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/utils/say.dart';
import '../../../domain/usecases/suggest_calories.dart';
import '../../controllers/nutrition_controller.dart';
import '../../controllers/profile_controller.dart';
import '../../widgets/ui.dart';

class GoalsPage extends StatefulWidget {
  const GoalsPage({super.key});

  @override
  State<GoalsPage> createState() => _GoalsPageState();
}

class _GoalsPageState extends State<GoalsPage> {
  final _log = Get.find<NutritionController>();
  late double _calories = _log.calorieGoal.value;
  late final _protein = TextEditingController(
    text: _log.proteinGoal.value.round().toString(),
  );
  late final _carbs = TextEditingController(
    text: _log.carbGoal.value.round().toString(),
  );
  late final _fat = TextEditingController(
    text: _log.fatGoal.value.round().toString(),
  );

  @override
  void dispose() {
    _protein.dispose();
    _carbs.dispose();
    _fat.dispose();
    super.dispose();
  }

  double _n(TextEditingController c) => double.tryParse(c.text) ?? 0;

  double get _suggested {
    final p = Get.find<ProfileController>();
    return suggestCalories(
      weightKg: p.currentWeight.value,
      heightCm: p.height.value,
      age: p.age.value,
      gender: p.gender.value,
      activity: p.activityLevelChoice.value,
    ).toDouble();
  }

  void _save() {
    final (p, c, f) = (_n(_protein), _n(_carbs), _n(_fat));
    if (p <= 0 || c <= 0 || f <= 0 || p > 500 || c > 900 || f > 400) {
      return say('Enter each macro in grams');
    }
    Navigator.pop(context);
    _log.updateGoals(calories: _calories, proteins: p, carbs: c, fats: f);
    say('Goals saved');
  }

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Daily goal',
    footer: BigButton('Save', onTap: _save),
    children: [
      const SizedBox(height: 12),
      CalorieStepper(
        value: _calories,
        suggested: _suggested,
        onChanged: (v) => setState(() => _calories = v),
      ),
      const SectionTitle('Macros'),
      for (final (label, c) in [
        ('Protein (g)', _protein),
        ('Carbs (g)', _carbs),
        ('Fat (g)', _fat),
      ])
        Field(
          label,
          controller: c,
          number: true,
          onChanged: (_) => setState(() {}),
        ),
      Text(
        'These add up to '
        '${fmt(_n(_protein) * 4 + _n(_carbs) * 4 + _n(_fat) * 9)} calories.',
        style: context.text.bodySmall,
      ),
    ],
  );
}

class CalorieStepper extends StatelessWidget {
  const CalorieStepper({
    super.key,
    required this.value,
    required this.suggested,
    required this.onChanged,
  });

  final double value;
  final double suggested;
  final ValueChanged<double> onChanged;

  void _step(double by) => onChanged((value + by).clamp(800, 6000).toDouble());

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        children: [
          RoundButton(
            Icons.remove_rounded,
            label: '50 calories less',
            onTap: value <= 800 ? null : () => _step(-50),
          ),
          Expanded(
            child: Column(
              children: [
                FittedBox(
                  child: Text(fmt(value), style: context.text.displayMedium),
                ),
                Text(
                  'calories a day',
                  style: context.text.bodyMedium?.copyWith(
                    color: context.muted,
                  ),
                ),
              ],
            ),
          ),
          RoundButton(
            Icons.add_rounded,
            label: '50 calories more',
            onTap: value >= 6000 ? null : () => _step(50),
          ),
        ],
      ),
      const SizedBox(height: 8),
      TextButton(
        onPressed: value == suggested ? null : () => onChanged(suggested),
        child: Text('Use suggested, ${fmt(suggested)}'),
      ),
    ],
  );
}
