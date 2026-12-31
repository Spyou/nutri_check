import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/profile_controller.dart';
import '../../widgets/ui.dart';
import 'export_page.dart';

class AccountPage extends GetView<ProfileController> {
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Account',
    children: [
      Obx(() => ValueRow('Signed in as', controller.userEmail.value)),
      const SizedBox(height: 20),
      BigButton(
        'Sign out',
        kind: ButtonKind.quiet,
        onTap: controller.signOut,
      ),
      Center(
        child: TextButton(
          style: TextButton.styleFrom(foregroundColor: context.colors.error),
          onPressed: () => Get.to<void>(() => const DeleteAccountPage()),
          child: const Text('Delete account'),
        ),
      ),
    ],
  );
}

class DeleteAccountPage extends GetView<ProfileController> {
  const DeleteAccountPage({super.key});

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Delete account',
    children: [
      const SizedBox(height: 12),
      Text('This cannot be undone', style: context.text.headlineMedium),
      const SizedBox(height: 8),
      Text(
        'Your meals, weight history, goals and profile will be deleted. '
        'Export your data first if you want a copy.',
        style: context.text.bodyMedium?.copyWith(color: context.muted),
      ),
      const SizedBox(height: 24),
      BigButton(
        'Export first',
        kind: ButtonKind.quiet,
        onTap: () => Get.to<void>(() => const ExportPage()),
      ),
      const SizedBox(height: 12),
      Obx(
        () => BigButton(
          'Delete my account',
          kind: ButtonKind.danger,
          busy: controller.isLoading.value,
          onTap: controller.deleteAccount,
        ),
      ),
      const SizedBox(height: 12),
      Text(
        'You will confirm with your password, or with Google if you signed in '
        'that way.',
        style: context.text.bodySmall,
      ),
    ],
  );
}
