import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/utils/say.dart';
import '../../../core/utils/validators.dart';
import '../../controllers/auth_controller.dart';
import '../../widgets/ui.dart';
import 'signup_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _auth = Get.find<AuthController>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _emailError;
  String? _passwordError;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _signIn() {
    final email = _email.text.trim();
    setState(() {
      _emailError = Validators.email(email);
      _passwordError = _password.text.isEmpty ? 'Enter your password' : null;
    });
    if (_emailError != null || _passwordError != null) return;
    FocusScope.of(context).unfocus();
    _auth.signInWithEmailAndPassword(email, _password.text);
  }

  void _forgot() {
    final email = _email.text.trim();
    if (Validators.email(email) != null) {
      return say('Enter your email first');
    }
    _auth.resetPassword(email);
  }

  @override
  Widget build(BuildContext context) => AuthLayout(
    title: 'Welcome back',
    subtitle: 'Sign in to keep tracking.',
    fields: [
      Field(
        'Email',
        controller: _email,
        keyboard: TextInputType.emailAddress,
        autofill: AutofillHints.email,
        error: _emailError,
      ),
      Field(
        'Password',
        controller: _password,
        obscure: true,
        autofill: AutofillHints.password,
        error: _passwordError,
        onDone: _signIn,
      ),
    ],
    action: 'Sign in',
    onAction: _signIn,
    extra: TextButton(
      onPressed: _forgot,
      child: const Text('Forgot password?'),
    ),
    switchLabel: 'New here? Create an account',
    onSwitch: () => Get.to<void>(() => const SignupPage()),
  );
}

/// The frame shared by signing in and signing up.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.title,
    required this.subtitle,
    required this.fields,
    required this.action,
    required this.onAction,
    required this.switchLabel,
    required this.onSwitch,
    this.extra,
  });

  final String title;
  final String subtitle;
  final List<Widget> fields;
  final String action;
  final VoidCallback onAction;
  final String switchLabel;
  final VoidCallback onSwitch;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthController>();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: AutofillGroup(
              child: Obx(
                () => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Align(alignment: Alignment.centerLeft, child: Logo()),
                    const SizedBox(height: 24),
                    Text(title, style: context.text.headlineLarge),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: context.text.bodyMedium?.copyWith(
                        color: context.muted,
                      ),
                    ),
                    const SizedBox(height: 24),
                    ...fields,
                    const SizedBox(height: 4),
                    BigButton(
                      action,
                      onTap: onAction,
                      busy: auth.isLoading.value,
                    ),
                    if (extra != null) Center(child: extra) else
                      const SizedBox(height: 12),
                    BigButton(
                      'Continue with Google',
                      kind: ButtonKind.quiet,
                      onTap: auth.isLoading.value
                          ? null
                          : auth.signInWithGoogle,
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton(
                        onPressed: onSwitch,
                        child: Text(switchLabel),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
