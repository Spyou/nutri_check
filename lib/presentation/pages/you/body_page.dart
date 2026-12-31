import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/utils/say.dart';
import '../../../domain/usecases/suggest_calories.dart';
import '../../controllers/profile_controller.dart';
import '../../widgets/ui.dart';

class BodyPage extends StatefulWidget {
  const BodyPage({super.key});

  @override
  State<BodyPage> createState() => _BodyPageState();
}

class _BodyPageState extends State<BodyPage> {
  final _p = Get.find<ProfileController>();
  late final _name = TextEditingController(text: _p.userName.value);
  late final _bio = TextEditingController(text: _p.userBio.value);
  late final _age = TextEditingController(text: '${_p.age.value}');
  late final _height = TextEditingController(text: _plain(_p.height.value));
  late final _weight = TextEditingController(
    text: _plain(_p.currentWeight.value),
  );
  late final _target = TextEditingController(
    text: _plain(_p.targetWeight.value),
  );
  late String _gender = _p.gender.value;
  late String _activity = _p.activityLevelChoice.value;

  static String _plain(double v) =>
      v == v.roundToDouble() ? '${v.round()}' : '$v';

  @override
  void dispose() {
    for (final c in [_name, _bio, _age, _height, _weight, _target]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final body = BodyNumbers.read(_age, _height, _weight, _target);
    final problem = _name.text.trim().isEmpty
        ? 'Enter your name'
        : body.problem;
    if (problem != null) return say(problem);
    final saved = await _p.updateProfile(
      name: _name.text,
      bio: _bio.text,
      currentWeight: body.weight,
      targetWeight: body.target,
      userHeight: body.height,
      userAge: body.age,
      userGender: _gender,
      activity: _activity,
    );
    if (!saved || !mounted) return;
    Navigator.pop(context);
    say('Saved');
  }

  @override
  Widget build(BuildContext context) => Obx(
    () => AppPage(
      title: 'Body details',
      footer: BigButton('Save', onTap: _save, busy: _p.isSaving.value),
      children: [
        const PhotoPicker(label: 'Change photo'),
        const SizedBox(height: 14),
        Field('Name', controller: _name, maxLength: 50),
        Field(
          'Bio',
          controller: _bio,
          maxLength: 120,
          hint: 'A short note about you',
        ),
        _pair(
          Field('Age', controller: _age, number: true),
          Field('Height (cm)', controller: _height, number: true),
        ),
        _pair(
          Field('Weight (kg)', controller: _weight, number: true),
          Field('Target weight (kg)', controller: _target, number: true),
        ),
        const SectionTitle('Gender'),
        GenderPicker(
          value: _gender,
          onChanged: (v) => setState(() => _gender = v),
        ),
        const SectionTitle('Activity'),
        ActivityPicker(
          value: _activity,
          onChanged: (v) => setState(() => _activity = v),
        ),
      ],
    ),
  );

  Widget _pair(Widget a, Widget b) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: a),
      const SizedBox(width: 12),
      Expanded(child: b),
    ],
  );
}

/// The four numbers, read from their fields and checked in one place.
class BodyNumbers {
  const BodyNumbers._(this.age, this.height, this.weight, this.target);

  factory BodyNumbers.read(
    TextEditingController age,
    TextEditingController height,
    TextEditingController weight,
    TextEditingController target,
  ) {
    double n(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0;
    return BodyNumbers._(n(age).round(), n(height), n(weight), n(target));
  }

  final int age;
  final double height;
  final double weight;
  final double target;

  bool get ageOk => age >= 13 && age <= 100;
  String? get problem => !ageOk
      ? 'Enter an age from 13 to 100'
      : measurementProblem;
  String? get measurementProblem => height < 100 || height > 250
      ? 'Enter a height from 100 to 250 cm'
      : weight < 30 || weight > 300
      ? 'Enter a weight from 30 to 300 kg'
      : target < 30 || target > 300
      ? 'Enter a target from 30 to 300 kg'
      : null;
}

class GenderPicker extends StatelessWidget {
  const GenderPicker({super.key, required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Segments(
    options: const {'Male': 'Male', 'Female': 'Female', 'Other': 'Other'},
    value: value,
    onChanged: onChanged,
  );
}

class ActivityPicker extends StatelessWidget {
  const ActivityPicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final String? value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final MapEntry(:key, value: (title, detail, _))
          in activityLevels.entries)
        Semantics(
          selected: key == value,
          button: true,
          child: ListRow(
            title: title,
            subtitle: detail,
            onTap: () => onChanged(key),
            trailing: Icon(
              Icons.check_rounded,
              color: key == value
                  ? context.colors.primary
                  : Colors.transparent,
            ),
          ),
        ),
    ],
  );
}

class PhotoPicker extends StatelessWidget {
  const PhotoPicker({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final p = Get.find<ProfileController>();
    return Obx(
      () => Pressable(
        onTap: p.isUploadingImage.value ? null : p.updateProfileImage,
        child: Column(
          children: [
            const SizedBox(height: 8),
            Avatar(
              name: p.userName.value,
              photo: p.profileImageUrl.value,
              size: 88,
              strong: true,
            ),
            const SizedBox(height: 10),
            Text(
              p.isUploadingImage.value ? 'Uploading' : label,
              style: context.text.titleMedium?.copyWith(
                color: context.colors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
