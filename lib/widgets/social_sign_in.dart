import 'package:flutter/material.dart';

import '../screens/auth/cas_login_screen.dart';
import '../services/auth_service.dart';
import 'auth_text_field.dart';
import 'consent_dialog.dart';

ButtonStyle _style() => OutlinedButton.styleFrom(
  minimumSize: const Size.fromHeight(46),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
);

/// A thin line, "or", a thin line.
class OrDivider extends StatelessWidget {
  const OrDivider({super.key});

  @override
  Widget build(BuildContext context) {
    const line = Expanded(child: Divider(height: 1, color: Color(0xFFE0E3E5)));
    return const Row(
      children: [
        line,
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'or',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: Color(0xFF6B7280),
            ),
          ),
        ),
        line,
      ],
    );
  }
}

/// "Login with CAS account", with the IIUM logo.
/// Save the logo as assets/images/iium_logo.png.
class CasButton extends StatelessWidget {
  const CasButton({super.key});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      style: _style(),
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const CasLoginScreen()),
      ),
      icon: Image.asset(
        'assets/images/iium_logo.png',
        height: 24,
        errorBuilder: (_, _, _) => const Icon(Icons.school_outlined),
      ),
      label: const Text('Login with CAS account'),
    );
  }
}

class GoogleButton extends StatefulWidget {
  const GoogleButton({super.key});

  @override
  State<GoogleButton> createState() => _GoogleButtonState();
}

class _GoogleButtonState extends State<GoogleButton> {
  bool _busy = false;

  Future<void> _go() async {
    if (!await ConsentDialog.ensure(context) || !mounted) return;
    setState(() => _busy = true);
    try {
      await AuthService.instance.signInWithGoogle();
    } catch (e) {
      if (mounted) {
        showAuthSnack(context, AuthService.friendlyError(e), error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      style: _style(),
      onPressed: _busy ? null : _go,
      icon: Image.asset(
        'assets/images/googleicon.jpg',
        height: 22,
        errorBuilder: (_, _, _) => const Icon(Icons.account_circle_outlined),
      ),
      label: const Text('Continue with Google'),
    );
  }
}

/// Tappable text with a thumb-sized touch area.
class LinkText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final VoidCallback? onTap;
  const LinkText(this.text, {super.key, required this.style, this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Align(
            alignment: Alignment.center,
            widthFactor: 1,
            child: Text(text, style: style),
          ),
        ),
      ),
    );
  }
}
