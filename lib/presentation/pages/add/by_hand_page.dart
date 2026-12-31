import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../domain/entities/food.dart';
import '../../widgets/ui.dart';
import 'check_food_page.dart';

/// Food typed in with its own values.
class ByHandPage extends StatefulWidget {
  const ByHandPage({super.key, this.name = ''});

  final String name;

  @override
  State<ByHandPage> createState() => _ByHandPageState();
}

class _ByHandPageState extends State<ByHandPage> {
  late final _name = TextEditingController(text: widget.name);
  final _calories = TextEditingController();
  final _protein = TextEditingController();
  final _carbs = TextEditingController();
  final _fat = TextEditingController();
  String? _nameError;
  String? _caloriesError;

  @override
  void dispose() {
    for (final c in [_name, _calories, _protein, _carbs, _fat]) {
      c.dispose();
    }
    super.dispose();
  }

  void _next() {
    double n(TextEditingController c) =>
        (double.tryParse(c.text) ?? 0).clamp(0, 1000).toDouble();
    final name = _name.text.trim();
    final kcal = double.tryParse(_calories.text) ?? 0;
    setState(() {
      _nameError = name.isEmpty ? 'Enter a name.' : null;
      _caloriesError = kcal > 0 && kcal <= 5000
          ? null
          : 'Enter calories from 1 to 5,000.';
    });
    if (_nameError != null || _caloriesError != null) return;
    FocusScope.of(context).unfocus();
    Get.to<void>(
      () => CheckFoodPage(
        food: Food(
          name: name,
          calories: kcal,
          proteins: n(_protein),
          carbs: n(_carbs),
          fat: n(_fat),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Add by hand',
    footer: BigButton('Continue', onTap: _next),
    children: [
      Field('Name', controller: _name, maxLength: 60, error: _nameError),
      Field(
        'Calories',
        controller: _calories,
        number: true,
        error: _caloriesError,
      ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Field(
              'Protein (g)',
              controller: _protein,
              number: true,
              hint: '0',
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Field(
              'Carbs (g)',
              controller: _carbs,
              number: true,
              hint: '0',
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Field(
              'Fat (g)',
              controller: _fat,
              number: true,
              hint: '0',
              onDone: _next,
            ),
          ),
        ],
      ),
    ],
  );
}
