import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/utils/say.dart';
import '../../controllers/profile_controller.dart';
import '../../widgets/ui.dart';

class HealthPage extends GetView<ProfileController> {
  const HealthPage({super.key});

  Future<void> _connect() async {
    if (!await controller.connectHealth()) {
      say('Health Connect was not allowed');
    }
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final p = controller;
    final busy = p.isSyncingHealth.value;
    final weight = p.healthLatestWeightKg.value;
    return AppPage(
      title: 'Health Connect',
      children: [
        if (p.healthConnected.value) ...[
          ValueRow('Steps today', fmt(p.healthStepsToday.value)),
          ValueRow(
            'Active calories today',
            fmt(p.healthActiveCaloriesToday.value),
          ),
          if (weight != null) ...[
            ValueRow('Latest weight', '${fmt1(weight)} kg'),
            if ((weight - p.currentWeight.value).abs() >= .1)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () {
                    p.updateWeight(weight);
                    say('Weight logged');
                  },
                  child: const Text('Use this weight'),
                ),
              ),
          ],
          const SizedBox(height: 20),
          BigButton(
            'Sync now',
            kind: ButtonKind.quiet,
            busy: busy,
            onTap: p.refreshHealthData,
          ),
          Center(
            child: TextButton(
              style: TextButton.styleFrom(
                foregroundColor: context.colors.error,
              ),
              onPressed: p.disconnectHealth,
              child: const Text('Disconnect'),
            ),
          ),
        ] else ...[
          const SizedBox(height: 12),
          Text('Count your activity', style: context.text.headlineMedium),
          const SizedBox(height: 8),
          Text(
            'Connect to read steps, weight and active calories. Burned '
            'calories are added to your daily goal.',
            style: context.text.bodyMedium?.copyWith(color: context.muted),
          ),
          const SizedBox(height: 24),
          if (p.healthAvailable.value || busy)
            BigButton('Connect', busy: busy, onTap: _connect)
          else
            BigButton('Get Health Connect', onTap: p.installHealthConnect),
        ],
        const SizedBox(height: 16),
        Text(
          'NutriCore only reads this data. It never writes to Health Connect.',
          style: context.text.bodySmall,
        ),
      ],
    );
  });
}
