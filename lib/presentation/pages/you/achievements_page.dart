import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/profile_controller.dart';
import '../../widgets/ui.dart';

class AchievementsPage extends GetView<ProfileController> {
  const AchievementsPage({super.key});

  @override
  Widget build(BuildContext context) => Obx(() {
    final all = controller.achievements.toList();
    final won = all.where((a) => a['unlocked'] == true);
    final rest = all.where((a) => a['unlocked'] != true);
    return AppPage(
      title: 'Achievements',
      children: [for (final a in won.followedBy(rest)) _row(context, a)],
    );
  });

  Widget _row(BuildContext context, Map<String, dynamic> a) {
    final won = a['unlocked'] == true;
    final now = (a['progress'] as num?) ?? 0;
    final max = (a['progressMax'] as num?) ?? 1;
    final c = context.colors;
    return ListRow(
      title: a['title'] as String,
      subtitle: a['description'] as String,
      leading: IconTile(
        won ? Icons.emoji_events_rounded : Icons.lock_outline_rounded,
        color: won ? c.onPrimary : null,
        background: won ? c.primary : null,
      ),
      trailing: won || max <= 1
          ? null
          : Text('${fmt(now)} / ${fmt(max)}', style: context.text.bodySmall),
    );
  }
}
