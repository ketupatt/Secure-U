import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../../core/app_colors.dart';
import '../../services/auth_service.dart';
import '../../widgets/auth_text_field.dart';
import '../../widgets/social_sign_in.dart';
import 'forgot_password_screen.dart';
import 'signup_screen.dart';

const String _logoAsset = 'assets/images/SecureU_logo.png';
const String _cardBgAsset = 'assets/images/header.png';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hidePassword = true;
  bool _loading = false;

  // Convenience cooldown. The REAL protection is server-side (Supabase rate
  // limits + the lockout hook in 002_login_rate_limit.sql), because anyone
  // can bypass an app-side counter.
  int _fails = 0;
  DateTime? _lockedUntil;
  Timer? _lockTimer;

  @override
  void initState() {
    super.initState();
    // A guest session left over from an earlier visit is cleared here.
    if (AuthService.instance.isGuest) {
      AuthService.instance.signOut().catchError((_) {});
    }
  }

  @override
  void dispose() {
    _lockTimer?.cancel();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    FocusScope.of(context).unfocus();

    final lock = _lockedUntil;
    if (lock != null && DateTime.now().isBefore(lock)) {
      final s = lock.difference(DateTime.now()).inSeconds + 1;
      showAuthSnack(
        context,
        'Too many attempts. Try again in ${s}s.',
        error: true,
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);
    try {
      await AuthService.instance.signIn(
        email: _email.text,
        password: _password.text,
      );
      _fails = 0;
      // AuthGate sees the new session and opens the dashboard.
    } catch (e) {
      if (!mounted) return;
      final msg = e is AuthException ? e.message.toLowerCase() : '';
      if (msg.contains('email not confirmed')) {
        await _offerResend();
      } else {
        if (msg.contains('invalid login credentials') && ++_fails >= 5) {
          _fails = 0;
          _lockedUntil = DateTime.now().add(const Duration(seconds: 60));
          _lockTimer?.cancel();
          _lockTimer = Timer(
            const Duration(seconds: 60),
            () => _lockedUntil = null,
          );
        }
        showAuthSnack(context, AuthService.friendlyError(e), error: true);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _offerResend() async {
    final resend = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Verify your email'),
        content: const Text(
          'Your email is not verified yet. Open the link we sent you, '
          'then log in. Need a new link?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Close'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Resend email'),
          ),
        ],
      ),
    );
    if (resend != true || !mounted) return;
    try {
      await AuthService.instance.resendVerification(_email.text);
      if (mounted) showAuthSnack(context, 'Verification email sent.');
    } catch (e) {
      if (mounted) {
        showAuthSnack(context, AuthService.friendlyError(e), error: true);
      }
    }
  }

  static const double _fieldHeight = 44;

  InputDecoration _decoration(String hint, {Widget? suffix}) {
    OutlineInputBorder border(Color c, double w) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c, width: w),
    );

    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.black38, fontSize: 12),
      suffixIcon: suffix,
      isDense: true,
      filled: true,
      fillColor: Colors.white.withValues(
        alpha: 0.65,
      ), // lower = more see-through
      constraints: const BoxConstraints(minHeight: _fieldHeight),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      enabledBorder: border(Colors.transparent, 0),
      focusedBorder: border(AppColors.teal, 1.6),
      errorBorder: border(AppColors.danger, 1.4),
      focusedErrorBorder: border(AppColors.danger, 1.6),
      errorStyle: const TextStyle(
        color: Colors.redAccent,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8, left: 2),
    child: Text(
      text,
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
    ),
  );

  // Box wallpaper
  Widget _card() {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          // Lower alpha = more see-through.
          colors: [Color(0x80A9D3D0), Color(0x801B9490)],
        ),
        boxShadow: const [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 12,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              _cardBgAsset,
              fit: BoxFit.cover,
              opacity: const AlwaysStoppedAnimation(0.55), // wallpaper strength
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _label('Email'),
                TextFormField(
                  controller: _email,
                  style: const TextStyle(fontSize: 12),
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  decoration: _decoration('Enter your email'),
                  validator: Validators.email,
                ),
                const SizedBox(height: 18),
                _label('Password'),
                TextFormField(
                  controller: _password,
                  style: const TextStyle(fontSize: 12),
                  obscureText: _hidePassword,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  onFieldSubmitted: (_) => _login(),
                  decoration: _decoration(
                    'Enter your Password',
                    suffix: IconButton(
                      icon: Icon(
                        _hidePassword ? Icons.visibility_off : Icons.visibility,
                        color: AppColors.teal,
                        size: 20,
                      ),
                      onPressed: () =>
                          setState(() => _hidePassword = !_hidePassword),
                    ),
                  ),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'Password is required' : null,
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: LinkText(
                    'Forgot Password?',
                    onTap: _loading
                        ? null
                        : () => ForgotPasswordScreen.show(
                            context,
                            initialEmail: _email.text.trim(),
                          ),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      shadows: [Shadow(color: Colors.black26, blurRadius: 4)],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Form(
                  key: _formKey,
                  child: AutofillGroup(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 24),
                        Center(
                          child: Image.asset(
                            _logoAsset,
                            height: 90,
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.shield,
                              size: 80,
                              color: AppColors.teal,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Welcome back',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                            color: AppColors.teal,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Log into your account',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 36),
                        _card(),
                        const SizedBox(height: 44),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: SizedBox(
                            height: 46,
                            child: ElevatedButton(
                              onPressed: _loading ? null : _login,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.gold,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                textStyle: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                ),
                                elevation: 4,
                              ),
                              child: _loading
                                  ? const SizedBox(
                                      height: 22,
                                      width: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.4,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('Login'),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 10),
                          child: Column(
                            children: [
                              OrDivider(),
                              SizedBox(height: 16),
                              CasButton(),
                              SizedBox(height: 12),
                              GoogleButton(),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          "You'll stay signed in until you log out.",
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11, color: Colors.black54),
                        ),
                        const SizedBox(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text(
                              "Don't have an account? ",
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                            LinkText(
                              'Sign up',
                              onTap: _loading
                                  ? null
                                  : () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => const SignUpScreen(),
                                      ),
                                    ),
                              style: const TextStyle(
                                color: AppColors.teal,
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
