import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/profile_controller.dart';
import '../../widgets/ui.dart';

class ExportPage extends GetView<ProfileController> {
  const ExportPage({super.key});

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Export my data',
    children: [
      const SizedBox(height: 12),
      Text('Take your data with you', style: context.text.headlineMedium),
      const SizedBox(height: 8),
      Text(
        'You get one file with your profile, goals, weight history and every '
        'meal you logged. You choose where to save or send it.',
        style: context.text.bodyMedium?.copyWith(color: context.muted),
      ),
      const SizedBox(height: 24),
      Obx(
        () => BigButton(
          'Export',
          busy: controller.isExporting.value,
          onTap: controller.exportUserData,
        ),
      ),
    ],
  );
}
