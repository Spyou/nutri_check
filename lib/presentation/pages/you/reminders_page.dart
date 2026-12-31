import 'package:flutter/material.dart';

import '../../../core/utils/say.dart';
import '../../services/reminder_service.dart';
import '../../widgets/ui.dart';

class RemindersPage extends StatefulWidget {
  const RemindersPage({super.key});

  @override
  State<RemindersPage> createState() => _RemindersPageState();
}

class _RemindersPageState extends State<RemindersPage> {
  final _service = ReminderService.to;

  Future<void> _set(Reminder r, bool on) async {
    final allowed = await _service.setOn(r, on);
    if (!mounted) return;
    setState(() {});
    if (!allowed) say('Allow notifications for NutriCore in phone settings');
  }

  Future<void> _pickTime(Reminder r) async {
    final time = await showTimePicker(
      context: context,
      initialTime: _service.timeOf(r),
    );
    if (time == null) return;
    await _service.setTime(r, time);
    if (mounted) setState(() {});
  }

  Widget _row(Reminder r, String title, String detail) => SwitchRow(
    title,
    detail,
    value: _service.isOn(r),
    onChanged: (on) => _set(r, on),
    extra: !r.isMeal
        ? null
        : Pressable(
            label: '$title time',
            onTap: () => _pickTime(r),
            child: Container(
              height: 44,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: context.fill,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                _service.timeOf(r).format(context),
                style: context.text.labelMedium,
              ),
            ),
          ),
  );

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Reminders',
    children: [
      const SectionTitle('Meals'),
      _row(Reminder.breakfast, 'Breakfast', 'Remind me to log'),
      _row(Reminder.lunch, 'Lunch', 'Remind me to log'),
      _row(Reminder.dinner, 'Dinner', 'Remind me to log'),
      const SectionTitle('Through the day'),
      _row(Reminder.hydration, 'Water', 'Every 2 hours, 8 AM to 10 PM'),
      _row(Reminder.protein, 'Protein', 'At 3 PM and 8:30 PM'),
      const SectionTitle('Summaries'),
      _row(Reminder.evening, 'Evening review', 'Every day at 9 PM'),
      _row(Reminder.weekly, 'Weekly report', 'Sundays at 6 PM'),
      const SizedBox(height: 16),
      Text(
        'To save battery, your phone may show a reminder up to an hour late.',
        style: context.text.bodySmall,
      ),
    ],
  );
}
