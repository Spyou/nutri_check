import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/utils/validators.dart';
import '../../controllers/auth_controller.dart';
import '../../widgets/ui.dart';
import 'login_page.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final _auth = Get.find<AuthController>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _nameError;
  String? _emailError;
  String? _passwordError;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _create() {
    final name = _name.text.trim();
    final email = _email.text.trim();
    setState(() {
      _nameError = name.isEmpty ? 'Enter your name' : null;
      _emailError = Validators.email(email);
      _passwordError = Validators.password(_password.text);
    });
    if ((_nameError ?? _emailError ?? _passwordError) != null) return;
    FocusScope.of(context).unfocus();
    _auth.signUpWithEmailAndPassword(email, _password.text, name);
  }

  @override
  Widget build(BuildContext context) => AuthLayout(
    title: 'Create your account',
    subtitle: 'Takes less than a minute.',
    fields: [
      Field(
        'Name',
        controller: _name,
        maxLength: 50,
        autofill: AutofillHints.name,
        error: _nameError,
      ),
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
        autofill: AutofillHints.newPassword,
        error: _passwordError,
        onDone: _create,
      ),
    ],
    action: 'Create account',
    onAction: _create,
    switchLabel: 'Have an account? Sign in',
    onSwitch: () => Navigator.of(context).maybePop(),
  );
}
