import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../domain/usecases/suggest_calories.dart';
import '../../controllers/nutrition_controller.dart';
import '../../controllers/profile_controller.dart';
import '../../services/reminder_service.dart';
import '../../widgets/ui.dart';
import 'about_page.dart';
import 'account_page.dart';
import 'achievements_page.dart';
import 'appearance_page.dart';
import 'body_page.dart';
import 'export_page.dart';
import 'goals_page.dart';
import 'health_page.dart';
import 'reminders_page.dart';

class YouPage extends StatefulWidget {
  const YouPage({super.key});

  @override
  State<YouPage> createState() => _YouPageState();
}

class _YouPageState extends State<YouPage> {
  final _profile = Get.find<ProfileController>();
  final _log = Get.find<NutritionController>();

  Future<void> _open(Widget page) async {
    await Get.to<void>(() => page);
    if (mounted) setState(() {}); // Reminders aren't observable.
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final p = _profile;
    final on = Reminder.values.where(ReminderService.to.isOn).length;
    final won = p.achievements.where((a) => a['unlocked'] == true).length;
    final activity =
        activityLevels[p.activityLevelChoice.value] ??
        activityLevels['moderate']!;
    final bio = p.userBio.value.trim();
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: EdgeInsets.fromLTRB(20, 14, 20, context.tabBottom),
        children: [
          Text('You', style: context.text.headlineMedium),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                Avatar(
                  name: p.userName.value,
                  photo: p.profileImageUrl.value,
                  size: 72,
                  strong: true,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.userName.value,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.headlineMedium,
                      ),
                      Text(
                        bio.isEmpty
                            ? 'Member since '
                                  '${DateFormat('MMM y').format(p.joinDate.value)}'
                            : bio,
                        style: context.text.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          LinkRow(
            'Daily goal',
            '${fmt(_log.calorieGoal.value)} calories, '
                '${fmt(_log.proteinGoal.value)} g protein',
            onTap: () => _open(const GoalsPage()),
          ),
          LinkRow(
            'Body details',
            '${fmt(p.height.value)} cm, ${fmt1(p.currentWeight.value)} kg, '
                '${activity.$1.toLowerCase()}',
            onTap: () => _open(const BodyPage()),
          ),
          LinkRow(
            'Reminders',
            on == 0 ? 'Off' : '$on on',
            onTap: () => _open(const RemindersPage()),
          ),
          LinkRow(
            'Health Connect',
            p.healthConnected.value ? 'Connected' : 'Not connected',
            onTap: () => _open(const HealthPage()),
          ),
          LinkRow(
            'Achievements',
            '$won of ${p.achievements.length} unlocked',
            onTap: () => _open(const AchievementsPage()),
          ),
          LinkRow(
            'Appearance',
            'Theme and colour',
            onTap: () => _open(const AppearancePage()),
          ),
          LinkRow(
            'Export my data',
            'Save a copy',
            onTap: () => _open(const ExportPage()),
          ),
          LinkRow(
            'Account',
            'Sign out or delete account',
            onTap: () => _open(const AccountPage()),
          ),
          LinkRow(
            'About and tips',
            'Version, contact, support the app',
            onTap: () => _open(const AboutPage()),
          ),
        ],
      ),
    );
  });
}
