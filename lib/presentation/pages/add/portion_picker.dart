import 'package:flutter/material.dart';

import '../../widgets/ui.dart';

/// How much was eaten, in servings or, when a serving's weight is known, grams.
class PortionPicker extends StatefulWidget {
  const PortionPicker({
    super.key,
    required this.grams,
    required this.servings,
    required this.onChanged,
  });

  /// Weight of one serving.
  final double? grams;
  final double servings;
  final ValueChanged<double> onChanged;

  @override
  State<PortionPicker> createState() => _PortionPickerState();
}

class _PortionPickerState extends State<PortionPicker> {
  final _grams = TextEditingController();
  bool _byWeight = false;

  double get _servings => widget.servings;

  @override
  void dispose() {
    _grams.dispose();
    super.dispose();
  }

  void _step(double by) => widget.onChanged(
    (((_servings + by) * 2).round() / 2).clamp(.5, 20).toDouble(),
  );

  void _setGrams(String text) {
    final g = double.tryParse(text) ?? 0;
    widget.onChanged(g.clamp(0, 5000) / widget.grams!);
  }

  void _switchUnit() {
    setState(() => _byWeight = !_byWeight);
    if (_byWeight) {
      _grams.text = (_servings * widget.grams!).round().toString();
    } else if (_servings <= 0) {
      widget.onChanged(1);
    }
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_byWeight ? 'Grams' : 'Servings'),
            if ((widget.grams ?? 0) > 0)
              TextButton(
                onPressed: _switchUnit,
                child: Text(_byWeight ? 'Use servings' : 'Use grams'),
              ),
          ],
        ),
      ),
      if (_byWeight)
        SizedBox(
          width: 120,
          child: Semantics(
            label: 'Weight in grams',
            child: TextField(
              controller: _grams,
              autofocus: true,
              textAlign: TextAlign.end,
              keyboardType: TextInputType.number,
              style: context.text.titleLarge,
              decoration: fieldLook(context),
              onChanged: _setGrams,
            ),
          ),
        )
      else ...[
        RoundButton(
          Icons.remove_rounded,
          label: 'Less',
          onTap: _servings <= .5 ? null : () => _step(-.5),
        ),
        SizedBox(
          width: 56,
          child: Text(
            fmt1(_servings),
            textAlign: TextAlign.center,
            style: context.text.titleLarge,
          ),
        ),
        RoundButton(
          Icons.add_rounded,
          label: 'More',
          onTap: _servings >= 20 ? null : () => _step(.5),
        ),
      ],
    ],
  );
}
