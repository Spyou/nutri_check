import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/services/iap_service.dart';
import '../../../core/utils/say.dart';
import '../../widgets/ui.dart';

class AboutPage extends StatefulWidget {
  const AboutPage({super.key});

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  final _store = IapService.instance;
  List<ProductDetails>? _tips; // Null while loading.

  @override
  void initState() {
    super.initState();
    _store.onTip((_) => say('Thank you for the tip'));
    _store.init().then((_) {
      if (mounted) setState(() => _tips = _store.products);
    });
  }

  @override
  void dispose() {
    _store.onTip(null);
    super.dispose();
  }

  Future<void> _open(String url) async {
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      // Handled below.
    }
    if (!opened) say('No app on this phone can open that');
  }

  Future<void> _tip(ProductDetails tip) async {
    if (!await _store.buy(tip)) say('Google Play could not start the tip');
  }

  @override
  Widget build(BuildContext context) {
    final quiet = context.text.bodyMedium?.copyWith(color: context.muted);
    final tips = _tips ?? const <ProductDetails>[];
    return AppPage(
      title: 'About and tips',
      children: [
        const SizedBox(height: 12),
        const Align(alignment: Alignment.centerLeft, child: Logo(size: 56)),
        const SizedBox(height: 12),
        Text('NutriCore', style: context.text.headlineMedium),
        const SizedBox(height: 4),
        Text(
          'Version ${AppConfig.version}. Built and maintained by one person.',
          style: quiet,
        ),
        const SectionTitle('Send a tip'),
        Text(
          _tips != null && tips.isEmpty
              ? 'Tips are not available right now.'
              : 'Tips keep the app free and without ads. Google Play handles '
                    'the payment.',
          style: quiet,
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            for (final (i, t) in tips.indexed) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: BigButton(
                  t.price,
                  kind: ButtonKind.quiet,
                  onTap: () => _tip(t),
                ),
              ),
            ],
          ],
        ),
        const SectionTitle('Contact'),
        LinkRow(
          'Email',
          'Questions and bug reports',
          onTap: () => _open('mailto:${AppConfig.supportEmail}'),
        ),
        LinkRow(
          'GitHub',
          'More from the developer',
          onTap: () => _open('https://github.com/spyou'),
        ),
        LinkRow(
          'LinkedIn',
          'The developer',
          onTap: () =>
              _open('https://linkedin.com/in/krishna-vishwakarma-8974b332a'),
        ),
        const SizedBox(height: 16),
        Text(
          'Product data from OpenFoodFacts, under the Open Database License.',
          style: context.text.bodySmall,
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => showLicensePage(
              context: context,
              applicationName: 'NutriCore',
              applicationVersion: AppConfig.version,
            ),
            child: const Text('Licences'),
          ),
        ),
      ],
    );
  }
}
