import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../core/services/insights_service.dart';
import '../../../core/utils/say.dart';
import '../../../domain/entities/daily_intake.dart';
import '../../controllers/nutrition_controller.dart';
import '../../controllers/profile_controller.dart';
import '../../widgets/ui.dart';
import '../you/achievements_page.dart';

double _average(Iterable<double> values) =>
    values.isEmpty ? 0 : values.reduce((a, b) => a + b) / values.length;

class ProgressPage extends StatefulWidget {
  const ProgressPage({super.key});

  @override
  State<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends State<ProgressPage> {
  final _log = Get.find<NutritionController>();
  final _profile = Get.find<ProfileController>();
  final _kg = TextEditingController();
  bool _month = false;

  @override
  void dispose() {
    _kg.dispose();
    super.dispose();
  }

  DateTime _ago(int days) {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day - days);
  }

  /// Days with meals, from [from] days ago up to and including [to] days ago.
  List<DailyIntake> _logged(int from, int to) => [
    for (var i = from; i >= to; i--)
      if (_log.history[_ago(i)] case final d? when d.meals.isNotEmpty) d,
  ];

  void _logWeight() {
    final kg = double.tryParse(_kg.text) ?? 0;
    if (kg < 30 || kg > 300) return say('Enter a weight from 30 to 300 kg');
    FocusScope.of(context).unfocus();
    _kg.clear();
    _profile.updateWeight(kg);
    say('Weight logged');
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Obx(
      () => ListView(
        padding: EdgeInsets.fromLTRB(20, 14, 20, context.tabBottom),
        children: [
          Text('Progress', style: context.text.headlineMedium),
          const SizedBox(height: 16),
          Segments(
            options: const {false: 'Week', true: 'Month'},
            value: _month,
            onChanged: (v) => setState(() => _month = v),
          ),
          const SizedBox(height: 20),
          ..._calories(context),
          const SizedBox(height: 20),
          WeekSummary(days: _logged(7, 1)),
          _line(context),
          ..._weight(context),
          _line(context),
          ..._streak(context),
        ],
      ),
    ),
  );

  Widget _line(BuildContext context) =>
      Divider(height: 49, color: context.colors.outlineVariant);

  Widget _headline(BuildContext context, String big, String side) => Row(
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    children: [
      Expanded(child: Text(big, style: context.text.headlineLarge)),
      Text(
        side,
        style: context.text.bodyMedium?.copyWith(color: context.muted),
      ),
    ],
  );

  Widget _under(BuildContext context, String text) => Text(
    text,
    style: context.text.bodyMedium?.copyWith(color: context.muted),
  );

  List<Widget> _calories(BuildContext context) {
    // Today isn't over, so it would pull the average down.
    final before = _logged(_month ? 28 : 6, 1);
    final average = _average(before.map((d) => d.totalCalories));
    final bars = _month
        ? [
            for (var w = 3; w >= 0; w--)
              (
                w == 0 ? 'This wk' : '$w wk ago',
                _average(
                  _logged(w * 7 + 6, w * 7).map((d) => d.totalCalories),
                ),
              ),
          ]
        : [
            for (var i = 6; i >= 0; i--)
              (
                DateFormat('EEEEE').format(_ago(i)),
                _log.history[_ago(i)]?.totalCalories ?? 0.0,
              ),
          ];
    return [
      _headline(
        context,
        before.isEmpty ? 'No average yet' : fmt(average),
        'goal ${fmt(_log.calorieGoal.value)}',
      ),
      _under(
        context,
        before.isEmpty
            ? 'It appears after your first full day.'
            : 'average calories on logged days, before today',
      ),
      const SizedBox(height: 18),
      _Bars(bars, goal: _log.calorieGoal.value),
    ];
  }

  List<Widget> _weight(BuildContext context) {
    final log = _profile.weightLog;
    final kg = log.isEmpty ? _profile.currentWeight.value : log.values.last;
    // 70 kg and 175 cm are what a profile holds before anyone fills it in.
    final known = log.isNotEmpty || kg != 70 || _profile.height.value != 175;
    final change = log.length < 2 ? 0.0 : kg - log.values.first;
    final bmi = kg / math.pow(_profile.height.value / 100, 2);
    return [
      _headline(
        context,
        known ? '${kg.toStringAsFixed(1)} kg' : 'Weight',
        known ? 'target ${fmt1(_profile.targetWeight.value)}' : '',
      ),
      _under(
        context,
        log.length < 2
            ? 'Log your weight now and then to see a trend.'
            : '${change.abs().toStringAsFixed(1)} kg '
                  '${change <= 0 ? 'down' : 'up'} since '
                  '${DateFormat('d MMM y').format(log.keys.first)}',
      ),
      if (log.length > 1) ...[
        const SizedBox(height: 14),
        SizedBox(
          height: 100,
          width: double.infinity,
          child: CustomPaint(
            painter: _WeightLine(Map.of(log), context.colors.primary),
          ),
        ),
      ],
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: Semantics(
              label: "Today's weight in kg",
              child: TextField(
                controller: _kg,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: context.text.bodyLarge,
                decoration: fieldLook(context, hint: "Today's weight"),
                onSubmitted: (_) => _logWeight(),
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(width: 92, child: BigButton('Log', onTap: _logWeight)),
        ],
      ),
      if (known) ...[
        _line(context),
        _headline(context, bmi.toStringAsFixed(1), 'healthy 18.5 to 25'),
        _under(context, 'BMI, ${_profile.bmiCategory.toLowerCase()}'),
        const SizedBox(height: 14),
        _BmiBar(bmi.toDouble()),
      ],
    ];
  }

  List<Widget> _streak(BuildContext context) {
    final days = _profile.streakDays.value;
    final best = _profile.bestStreakDays.value;
    final all = _profile.achievements;
    final won = all.where((a) => a['unlocked'] == true).length;
    return [
      _headline(
        context,
        '$days ${days == 1 ? 'day' : 'days'}',
        best > 0 ? 'best $best' : '',
      ),
      _under(context, 'logging streak'),
      const SizedBox(height: 8),
      ListRow(
        title: 'Achievements',
        subtitle: '$won of ${all.length} unlocked',
        leading: const IconTile(Icons.emoji_events_outlined),
        trailing: Icon(Icons.chevron_right_rounded, color: context.muted),
        line: false,
        onTap: () => Get.to<void>(() => const AchievementsPage()),
      ),
    ];
  }
}

/// A few plain sentences about the last seven full days.
class WeekSummary extends StatefulWidget {
  const WeekSummary({super.key, required this.days});

  final List<DailyIntake> days;

  @override
  State<WeekSummary> createState() => _WeekSummaryState();
}

class _WeekSummaryState extends State<WeekSummary> {
  String? _ai;
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    _ask();
  }

  @override
  void didUpdateWidget(WeekSummary old) {
    super.didUpdateWidget(old);
    _ask();
  }

  double _of(double Function(DailyIntake) value) =>
      _average(widget.days.map(value));

  Future<void> _ask() async {
    if (_asked || widget.days.length < 3) return;
    _asked = true;
    final weights = Get.find<ProfileController>().weightLog;
    final now = DateTime.now();
    final recent = [
      for (final e in weights.entries)
        if (now.difference(e.key).inDays <= 7) e.value,
    ];
    final text = await InsightsService.instance.weeklySummary(
      weekCalories: [for (final d in widget.days) d.totalCalories],
      avgProtein: _of((d) => d.totalProteins),
      avgCarbs: _of((d) => d.totalCarbs),
      avgFat: _of((d) => d.totalFats),
      activeDays: widget.days.length,
      weightChangeKg: recent.length < 2 ? 0 : recent.last - recent.first,
    );
    if (mounted) setState(() => _ai = text);
  }

  String get _plain {
    final n = widget.days.length;
    if (n == 0) return 'Log a few meals and your week is summed up here.';
    final goal = Get.find<NutritionController>().proteinGoal.value;
    final protein = _of((d) => d.totalProteins);
    return 'You logged $n of the last 7 days and averaged ${fmt(protein)} g '
        'of protein, against a goal of ${fmt(goal)} g.'
        '${protein < goal ? ' A protein-rich breakfast is an easy place to '
                  'start.' : ''}';
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: context.fill,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Your week', style: context.text.titleMedium),
        const SizedBox(height: 4),
        Text(_ai ?? _plain),
        if (_ai != null) ...[
          const SizedBox(height: 8),
          Text('Written by AI from your log', style: context.text.bodySmall),
        ],
      ],
    ),
  );
}

/// Calories per day or week, with the goal as a line across.
class _Bars extends StatelessWidget {
  const _Bars(this.bars, {required this.goal});

  final List<(String, double)> bars;
  final double goal;

  static const _height = 166.0;

  @override
  Widget build(BuildContext context) {
    final top = bars.fold(goal, (m, b) => math.max(m, b.$2)) * 1.05;
    double h(double v) => top <= 0 ? 0 : v / top * _height;
    return Semantics(
      label: [for (final b in bars) '${b.$1}: ${fmt(b.$2)}'].join(', '),
      child: ExcludeSemantics(
        child: SizedBox(
          height: _height + 26,
          child: Stack(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final (i, b) in bars.indexed)
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          AnimatedContainer(
                            duration: motion(context, 500),
                            curve: Curves.easeOutCubic,
                            margin: const EdgeInsets.symmetric(horizontal: 5),
                            height: math.max(3, h(b.$2)),
                            decoration: BoxDecoration(
                              color: i == bars.length - 1
                                  ? context.colors.primary
                                  : context.colors.primary.withValues(
                                      alpha: .35,
                                    ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          SizedBox(
                            height: 26,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: FittedBox(
                                child: Text(
                                  b.$1,
                                  style: context.text.labelSmall,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 26 + h(goal),
                child: Container(height: 1.5, color: context.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeightLine extends CustomPainter {
  const _WeightLine(this.log, this.color);

  final Map<DateTime, double> log;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final days = log.keys.toList();
    final low = log.values.reduce(math.min) - .3;
    final high = log.values.reduce(math.max) + .3;
    final span = math.max(1, days.last.difference(days.first).inHours);
    Offset at(DateTime d) => Offset(
      5 + d.difference(days.first).inHours / span * (size.width - 10),
      6 + (high - log[d]!) / (high - low) * (size.height - 12),
    );
    canvas
      ..drawPath(
        Path()..addPolygon([for (final d in days) at(d)], false),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      )
      ..drawCircle(at(days.last), 5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_WeightLine old) => true;
}

/// Under, healthy and over, from 15 to 30, with a mark at [bmi].
class _BmiBar extends StatelessWidget {
  const _BmiBar(this.bmi);

  final double bmi;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 20,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Row(
          children: [
            for (final (flex, color) in [
              (35, fatColor),
              (65, context.colors.primary),
              (50, carbsColor),
            ])
              Expanded(
                flex: flex,
                child: Container(
                  height: 8,
                  margin: const EdgeInsets.symmetric(horizontal: 1),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .55),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
          ],
        ),
        Align(
          alignment: Alignment(((bmi - 15) / 15).clamp(0, 1) * 2 - 1, 0),
          child: Container(
            width: 5,
            height: 20,
            decoration: BoxDecoration(
              color: context.colors.onSurface,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ],
    ),
  );
}
