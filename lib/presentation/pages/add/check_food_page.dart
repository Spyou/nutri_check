import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/utils/say.dart';
import '../../../domain/entities/food.dart';
import '../../../domain/entities/meal_entry.dart';
import '../../controllers/nutrition_controller.dart';
import '../../widgets/ui.dart';
import 'portion_picker.dart';
import 'quick_add_sheet.dart';

/// Shows a food in full before it is saved, whether it was scanned,
/// photographed, searched, typed in or is being edited.
class CheckFoodPage extends StatefulWidget {
  const CheckFoodPage({
    super.key,
    required this.food,
    this.note,
    this.editing,
    this.alternative,
  });

  final Food food;
  final String? note;
  final MealEntry? editing;

  /// The same portion with values from OpenFoodFacts, if a match turns up.
  final Future<Food?>? alternative;

  @override
  State<CheckFoodPage> createState() => _CheckFoodPageState();
}

class _CheckFoodPageState extends State<CheckFoodPage> {
  final _log = Get.find<NutritionController>();
  late final _notes = TextEditingController(text: widget.editing?.notes);

  late double _servings = widget.editing?.servings ?? 1;
  late MealType _type = widget.editing?.type ?? mealTypeNow();
  Food? _other;
  bool _useOther = false;

  late String _name = widget.food.name;

  Food get _food => _useOther ? _other! : widget.food;
  bool get _valid => _servings > 0;

  @override
  void initState() {
    super.initState();
    widget.alternative?.then((f) {
      if (mounted) setState(() => _other = f);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    final notes = _notes.text.trim();
    final old = widget.editing;
    Navigator.of(context).popUntil((route) => route.isFirst);
    // Whichever values are used, keep the name and picture shown here.
    final food = _named(_food);
    if (old == null) {
      _log.addFood(food, _type, servings: _servings, notes: notes);
    } else {
      _log.updateMeal(
        food.toMeal(
          id: old.id,
          type: _type,
          servings: _servings,
          notes: notes,
          timestamp: old.timestamp,
        ),
      );
    }
  }

  Food _named(Food f) => Food.fromJson({
    ...f.toJson(),
    'name': _name,
    'imageUrl': widget.food.imageUrl,
  });

  Future<void> _rename() async {
    final text = TextEditingController(text: _name);
    final name = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Name'),
        content: TextField(
          controller: text,
          autofocus: true,
          maxLength: 60,
          textCapitalization: TextCapitalization.sentences,
          decoration: fieldLook(dialog),
          onSubmitted: (v) => Navigator.pop(dialog, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, text.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (mounted && (name ?? '').trim().isNotEmpty) {
      setState(() => _name = name!.trim());
    }
  }

  void _toggleFavourite() {
    final food = _named(widget.food);
    _log.toggleFavourite(food);
    say(
      _log.favourites.contains(food)
          ? 'Added to favourites'
          : 'Removed from favourites',
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.editing;
    final photo = widget.food.imageUrl;
    final note = _useOther
        ? 'Values from ${_other!.name} on OpenFoodFacts.'
        : widget.note;
    return AppPage(
      title: editing == null ? 'Check and save' : 'Edit meal',
      footer: BigButton('Save', onTap: _valid ? _save : null),
      children: [
        if (FoodImage.has(photo)) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: SizedBox(
              height: 170,
              width: double.infinity,
              child: FoodImage.picture(
                photo!,
                fallback: ColoredBox(color: context.fill),
              ),
            ),
          ),
          const SizedBox(height: 18),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                _name,
                style: context.text.headlineMedium,
              ),
            ),
            const SizedBox(width: 12),
            Obx(() {
              final on = _log.favourites.contains(_named(widget.food));
              return RoundButton(
                on ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                label: on ? 'Remove from favourites' : 'Add to favourites',
                color: context.colors.primary,
                onTap: _toggleFavourite,
              );
            }),
          ],
        ),
        if (note != null) ...[
          const SizedBox(height: 4),
          Text(
            note,
            style: context.text.bodyMedium?.copyWith(color: context.muted),
          ),
        ],
        // A photo can be misread. Product names come from the packet.
        if (widget.alternative != null || editing != null)
          _link('Change name', _rename),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Flexible(
              child: FittedBox(
                child: Text(
                  fmt(_food.calories * _servings),
                  style: context.text.displayMedium,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'calories',
              style: context.text.bodyMedium?.copyWith(color: context.muted),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Macros(
          proteins: _food.proteins * _servings,
          carbs: _food.carbs * _servings,
          fat: _food.fat * _servings,
        ),
        if (_other != null)
          _link(
            _useOther ? 'Use the photo estimate' : 'Use OpenFoodFacts values',
            () => setState(() => _useOther = !_useOther),
          ),
        const SizedBox(height: 18),
        PortionPicker(
          grams: _food.grams,
          servings: _servings,
          onChanged: (s) => setState(() => _servings = s),
        ),
        const SizedBox(height: 16),
        Segments(
          options: {for (final t in MealType.values) t: t.label},
          value: _type,
          onChanged: (t) => setState(() => _type = t),
        ),
        const SizedBox(height: 16),
        Field('Note', controller: _notes, hint: 'Optional', maxLength: 200),
        _more(context),
        if (editing != null)
          Center(
            child: TextButton(
              style: TextButton.styleFrom(
                foregroundColor: context.colors.error,
              ),
              onPressed: () {
                Navigator.of(context).popUntil((route) => route.isFirst);
                _log.deleteMeal(editing);
              },
              child: const Text('Delete'),
            ),
          ),
      ],
    );
  }

  Widget _link(String label, VoidCallback onTap) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton(onPressed: onTap, child: Text(label)),
  );

  Widget _more(BuildContext context) {
    final f = _food;
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text(
          'More nutrition',
          style: context.text.titleMedium?.copyWith(
            color: context.colors.primary,
          ),
        ),
        children: [
          ValueRow('Fibre', '${fmt1(f.fiber * _servings)} g'),
          ValueRow('Sugar', '${fmt1(f.sugar * _servings)} g'),
          ValueRow('Sodium', '${fmt(f.sodium * _servings)} mg'),
          if (f.nutriScore != null) ValueRow('Nutri-Score', f.nutriScore!),
          if (_novaNames[f.nova] != null)
            ValueRow('Processing (NOVA)', _novaNames[f.nova]!),
          if ((f.ingredients ?? '').trim().isNotEmpty)
            ValueRow('Ingredients', f.ingredients!.trim()),
          if (f.barcode != null) ValueRow('Barcode', f.barcode!),
        ],
      ),
    );
  }

  static const _novaNames = {
    1: '1, minimally processed',
    2: '2, cooking ingredient',
    3: '3, processed',
    4: '4, ultra-processed',
  };
}
