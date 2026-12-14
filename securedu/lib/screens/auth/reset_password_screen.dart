import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../services/auth_service.dart';
import '../../widgets/auth_text_field.dart';

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);
    try {
      await AuthService.instance.updatePassword(_password.text);
      await AuthService.instance.signOut(); // log in fresh with new password
      if (mounted) showAuthSnack(context, 'Password updated. Please log in.');
    } catch (e) {
      if (mounted) {
        showAuthSnack(context, AuthService.friendlyError(e), error: true);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: SecureULogo(size: 90)),
                  const SizedBox(height: 24),
                  const Text(
                    'Set New Password',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Choose a strong password you have not used before.',
                    style: TextStyle(color: AppColors.mutedText),
                  ),
                  const SizedBox(height: 24),
                  AuthTextField(
                    controller: _password,
                    label: 'New Password',
                    hint: 'At least 8 characters',
                    icon: Icons.lock_outline,
                    obscure: true,
                    textInputAction: TextInputAction.next,
                    validator: Validators.password,
                  ),
                  const SizedBox(height: 14),
                  AuthTextField(
                    controller: _confirm,
                    label: 'Confirm New Password',
                    hint: 'Re-enter your password',
                    icon: Icons.lock_reset,
                    obscure: true,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _save(),
                    validator: (v) =>
                        v != _password.text ? 'Passwords do not match' : null,
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: _loading ? null : _save,
                    child: _loading
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Update Password'),
                  ),
                  TextButton(
                    // Leaves the recovery session so the app is not stuck here.
                    onPressed: _loading
                        ? null
                        : () => AuthService.instance.signOut(),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
