import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/utils/say.dart';
import '../../../domain/usecases/suggest_calories.dart';
import '../../controllers/auth_controller.dart';
import '../../controllers/nutrition_controller.dart';
import '../../controllers/profile_controller.dart';
import '../../widgets/ui.dart';
import '../main_page.dart';
import '../you/body_page.dart';
import '../you/goals_page.dart';

/// First-time setup: five short questions that end in a calorie goal.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  static const _steps = 5;

  final _profile = Get.find<ProfileController>();
  final _auth = Get.find<AuthController>();
  late final _name = TextEditingController(text: _knownName);
  final _age = TextEditingController();
  final _height = TextEditingController();
  final _weight = TextEditingController();
  final _target = TextEditingController();
  int _step = 0;
  String? _gender;
  String? _activity;
  double? _goal; // Only set once the person changes the suggestion.
  bool _saving = false;

  String get _knownName => [
    _profile.userName.value,
    _auth.userModel?.displayName,
    _auth.user?.displayName,
  ].map((n) => n?.trim() ?? '').firstWhere(
    (n) => n.isNotEmpty && n != 'Anonymous User' && n != 'User',
    orElse: () => '',
  );

  BodyNumbers get _body =>
      BodyNumbers.read(_age, _height, _weight, _target);

  double get _suggested => suggestCalories(
    weightKg: _body.weight,
    heightCm: _body.height,
    age: _body.age,
    gender: _gender ?? 'Other',
    activity: _activity ?? 'moderate',
  ).toDouble();

  @override
  void dispose() {
    for (final c in [_name, _age, _height, _weight, _target]) {
      c.dispose();
    }
    super.dispose();
  }

  String? get _missing => switch (_step) {
    0 => _name.text.trim().isEmpty ? 'Enter your name' : null,
    1 =>
      !_body.ageOk
          ? 'Enter an age from 13 to 100'
          : _gender == null
          ? 'Pick your gender'
          : null,
    2 => _body.measurementProblem,
    3 => _activity == null ? 'Pick one to continue' : null,
    _ => null,
  };

  void _next() {
    final missing = _missing;
    if (missing != null) return say(missing);
    FocusScope.of(context).unfocus();
    if (_step == _steps - 1) {
      _finish();
    } else {
      setState(() => _step++);
    }
  }

  void _back() => setState(() => _step--);

  Future<void> _skip() async {
    setState(() => _saving = true);
    await _auth.markOnboardingComplete();
    unawaited(Get.offAll<void>(() => const MainPage()));
  }

  Future<void> _finish() async {
    setState(() => _saving = true);
    final body = _body;
    final saved = await _profile.updateProfile(
      name: _name.text,
      currentWeight: body.weight,
      targetWeight: body.target,
      userHeight: body.height,
      userAge: body.age,
      userGender: _gender,
      activity: _activity,
    );
    if (!saved) {
      if (mounted) setState(() => _saving = false);
      return; // The reason is already on screen.
    }
    await Get.find<NutritionController>().updateGoals(
      calories: _goal ?? _suggested,
    );
    await _auth.markOnboardingComplete();
    unawaited(Get.offAll<void>(() => const MainPage()));
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _step == 0,
    onPopInvokedWithResult: (popped, _) {
      if (!popped && !_saving) _back();
    },
    child: Scaffold(
      bottomNavigationBar: Footer(
        child: BigButton(
          _step == _steps - 1 ? 'Get started' : 'Continue',
          onTap: _next,
          busy: _saving,
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Row(
                children: [
                  RoundButton(
                    Icons.arrow_back_rounded,
                    label: 'Back',
                    onTap: _step == 0 || _saving ? null : _back,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Semantics(
                      label: 'Step ${_step + 1} of $_steps',
                      child: SlimBar(
                        (_step + 1) / _steps,
                        color: context.colors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  TextButton(
                    onPressed: _saving ? null : _skip,
                    child: const Text('Skip'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: motion(context, 220),
                child: ListView(
                  key: ValueKey(_step),
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  children: _content(context),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  List<Widget> _heading(BuildContext context, String title, [String? text]) => [
    Text(title, style: context.text.headlineLarge),
    if (text != null) ...[
      const SizedBox(height: 4),
      Text(text, style: context.text.bodyMedium?.copyWith(color: context.muted)),
    ],
    const SizedBox(height: 20),
  ];

  List<Widget> _content(BuildContext context) => switch (_step) {
    0 => [
      ..._heading(context, 'What should we call you?'),
      const PhotoPicker(label: 'Add a photo'),
      const SizedBox(height: 20),
      Field('Name', controller: _name, maxLength: 50, onDone: _next),
    ],
    1 => [
      ..._heading(
        context,
        'A bit about you',
        'Used to work out your calorie goal.',
      ),
      Field('Age', controller: _age, number: true, onDone: _next),
      const SectionTitle('Gender'),
      GenderPicker(
        value: _gender ?? '',
        onChanged: (v) => setState(() => _gender = v),
      ),
    ],
    2 => [
      ..._heading(context, 'Your measurements'),
      Field('Height (cm)', controller: _height, number: true),
      Field('Current weight (kg)', controller: _weight, number: true),
      Field(
        'Target weight (kg)',
        controller: _target,
        number: true,
        onDone: _next,
      ),
    ],
    3 => [
      ..._heading(
        context,
        'How active are you?',
        'Pick what matches a typical week.',
      ),
      ActivityPicker(
        value: _activity,
        onChanged: (v) => setState(() => _activity = v),
      ),
    ],
    _ => [
      ..._heading(
        context,
        'Your daily goal',
        'Suggested from your answers. You can change it any time.',
      ),
      CalorieStepper(
        value: _goal ?? _suggested,
        suggested: _suggested,
        onChanged: (v) => setState(() => _goal = v),
      ),
    ],
  };
}
