import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../services/auth_service.dart';
import '../../widgets/auth_text_field.dart'; // Validators

/// Must stay false: true means NO reset email is ever sent (UI demo only).
const bool kPreviewForgotUi = false;

/// Forgot Password pop-up. Open it with:
///   ForgotPasswordScreen.show(context, initialEmail: ...);
class ForgotPasswordScreen extends StatefulWidget {
  final String initialEmail;
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});

  static Future<void> show(BuildContext context, {String initialEmail = ''}) {
    return showDialog<void>(
      context: context,
      barrierColor: const Color(0x99D9D9D9), // grey wash over the login page
      builder: (_) => ForgotPasswordScreen(initialEmail: initialEmail),
    );
  }

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _email = TextEditingController(
    text: widget.initialEmail,
  );
  late final TapGestureRecognizer _resendTap = TapGestureRecognizer()
    ..onTap = () => _send(resend: true);

  bool _sent = false;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _resendTap.dispose();
    super.dispose();
  }

  Future<void> _send({bool resend = false}) async {
    FocusScope.of(context).unfocus();
    if (!resend && !_formKey.currentState!.validate()) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    // UI preview (to show after click on button)
    if (kPreviewForgotUi) {
      await Future.delayed(const Duration(milliseconds: 700));
      if (mounted) {
        setState(() {
          _sent = true;
          _loading = false;
        });
      }
      return;
    }

    try {
      await AuthService.instance.sendPasswordReset(_email.text);
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) setState(() => _error = AuthService.friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ───────────────────────── pieces ─────────────────────────

  Widget _header() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 18),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock, color: AppColors.teal, size: 18),
              SizedBox(width: 8),
              Text(
                'Forgot Password',
                style: TextStyle(
                  color: AppColors.teal,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        Divider(height: 1, thickness: 1, color: Color(0xFFD9D9D9)),
      ],
    );
  }

  Widget _goldButton(String label, VoidCallback? onPressed) {
    return SizedBox(
      height: 40,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.gold,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          elevation: 4,
        ),
        child: _loading
            ? const SizedBox(
                height: 18,
                width: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              )
            : Text(label),
      ),
    );
  }

  Widget _formBody() {
    OutlineInputBorder border(Color c, [double w = 1.2]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: c, width: w),
    );

    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Center(
            child: Text(
              'Enter your Email to reset your password',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Registered Email',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _send(),
            style: const TextStyle(fontSize: 12),
            decoration: InputDecoration(
              hintText: 'Enter your registered email',
              hintStyle: const TextStyle(color: Colors.black38, fontSize: 11),
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              enabledBorder: border(AppColors.teal),
              focusedBorder: border(AppColors.teal, 1.8),
              errorBorder: border(AppColors.danger),
              focusedErrorBorder: border(AppColors.danger, 1.8),
              errorStyle: const TextStyle(fontSize: 11),
            ),
            validator: Validators.email,
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: const TextStyle(color: AppColors.danger, fontSize: 11),
            ),
          ],
          const SizedBox(height: 14),
          _goldButton('Send Reset Link', _loading ? null : _send),
          const SizedBox(height: 14),
          const Text(
            'A password reset link will be sent to your registered email address',
            style: TextStyle(fontSize: 10.5, color: Colors.black87),
          ),
        ],
      ),
    );
  }

  Widget _sentBody() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'A reset link has been sent to your email',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 18),
        Image.asset(
          'assets/images/stash_inbox.png',
          height: 64,
          width: 64,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => const Icon(
            Icons.move_to_inbox_outlined,
            size: 64,
            color: AppColors.teal,
          ),
        ),
        const SizedBox(height: 18),
        Text.rich(
          TextSpan(
            style: const TextStyle(fontSize: 11, color: Colors.black87),
            children: [
              const TextSpan(
                text: "Check your inbox for the link. Didn't get the email? ",
              ),
              TextSpan(
                text: 'Resend',
                recognizer: _resendTap,
                style: const TextStyle(
                  color: AppColors.teal,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          textAlign: TextAlign.center,
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.danger, fontSize: 11),
          ),
        ],
        const SizedBox(height: 16),
        _goldButton('Back to Login', () => Navigator.pop(context)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 10,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _header(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: AnimatedSize(
                duration: const Duration(milliseconds: 200),
                alignment: Alignment.topCenter,
                child: _sent ? _sentBody() : _formBody(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
