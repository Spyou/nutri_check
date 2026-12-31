import 'package:flutter/material.dart';

import '../widgets/ui.dart';

/// Shown until AuthController knows who is signed in and opens a page.
class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: Logo(size: 96)));
}
