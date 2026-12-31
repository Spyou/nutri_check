import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/services/theme_service.dart';
import '../../widgets/ui.dart';

class AppearancePage extends GetView<ThemeService> {
  const AppearancePage({super.key});

  @override
  Widget build(BuildContext context) => Obx(
    () => AppPage(
      title: 'Appearance',
      children: [
        const SectionTitle('Theme'),
        Segments(
          options: const {
            ThemeMode.light: 'Light',
            ThemeMode.dark: 'Dark',
            ThemeMode.system: 'Same as phone',
          },
          value: controller.mode.value,
          onChanged: controller.setMode,
        ),
        const SectionTitle('Colour'),
        if (controller.wallpaper.value != null)
          SwitchRow(
            'Match my wallpaper',
            "Uses your phone's colours",
            value: controller.matchWallpaper.value,
            onChanged: controller.setMatchWallpaper,
          ),
        const SizedBox(height: 16),
        Row(
          children: [
            for (final e in ThemeService.accents.entries)
              Expanded(child: _swatch(context, e.key, e.value)),
          ],
        ),
      ],
    ),
  );

  Widget _swatch(BuildContext context, String name, Color color) {
    final on =
        !controller.matchWallpaper.value && controller.accent.value == color;
    return Semantics(
      selected: on,
      child: Pressable(
        onTap: () => controller.setAccent(color),
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  width: 2.5,
                  color: on ? context.colors.onSurface : Colors.transparent,
                ),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
            ),
            const SizedBox(height: 6),
            Text(name, style: context.text.bodySmall),
          ],
        ),
      ),
    );
  }
}
