import 'package:flutter/material.dart';

/// DEMO ONLY: imitates the IIUM CAS login page to show the idea.
/// Use the phone's back button to leave. Nothing typed here is sent, stored or checked anywhere.
class CasLoginScreen extends StatefulWidget {
  const CasLoginScreen({super.key});

  @override
  State<CasLoginScreen> createState() => _CasLoginScreenState();
}

class _CasLoginScreenState extends State<CasLoginScreen> {
  static const _navy = Color(0xFF223D4D);
  static const _grey = Color(0xFFD4D4D4);
  static const _card = Color(0xFFEEEEEE);
  static const _green = Color(0xFF5CB85C);

  final _user = TextEditingController();
  final _pass = TextEditingController();
  bool _busy = false;

  bool get _ready => _user.text.trim().isNotEmpty && _pass.text.isNotEmpty;

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_ready || _busy) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    setState(() => _busy = false);
    _pass.clear();
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Demo only'),
        content: const Text(
          'This screen only shows how CAS login could look. '
          'Nothing was sent or saved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: Color(0xFF333333),
      ),
    ),
  );

  Widget _field(
    TextEditingController c, {
    bool obscure = false,
    TextInputAction action = TextInputAction.next,
    VoidCallback? onDone,
  }) => TextField(
    controller: c,
    obscureText: obscure,
    enableSuggestions: false,
    autocorrect: false,
    textInputAction: action,
    onChanged: (_) => setState(() {}),
    onSubmitted: (_) => onDone?.call(),
    style: const TextStyle(fontSize: 16),
    decoration: const InputDecoration(
      filled: true,
      fillColor: Colors.white,
      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: Color(0xFFD9D9D9)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: Color(0xFF666666), width: 1.4),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _navy,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                    child: Column(
                      children: [
                        ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(6),
                          ),
                          child: Container(
                            width: double.infinity,
                            color: _grey,
                            padding: const EdgeInsets.all(10),
                            child: Container(
                              color: Colors.white,
                              padding: const EdgeInsets.all(12),
                              child: Image.asset(
                                'assets/images/iium_logo.gif',
                                height: 72,
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) => const Text(
                                  'INTERNATIONAL ISLAMIC UNIVERSITY MALAYSIA',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                          ),
                        ),
                        ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(6),
                          ),
                          child: Container(
                            width: double.infinity,
                            color: _card,
                            padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _label('Username:'),
                                _field(_user),
                                const SizedBox(height: 22),
                                _label('Password:'),
                                _field(
                                  _pass,
                                  obscure: true,
                                  action: TextInputAction.done,
                                  onDone: _login,
                                ),
                                const SizedBox(height: 28),
                                SizedBox(
                                  width: double.infinity,
                                  height: 50,
                                  child: ElevatedButton(
                                    onPressed: _ready && !_busy ? _login : null,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: _green,
                                      disabledBackgroundColor: const Color(
                                        0xFFA8CC9A,
                                      ),
                                      foregroundColor: Colors.white,
                                      disabledForegroundColor: Colors.white,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                    child: _busy
                                        ? const SizedBox(
                                            height: 22,
                                            width: 22,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.4,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Text(
                                            'LOGIN',
                                            style: TextStyle(
                                              fontSize: 20,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            'Copyright © 2005–2017 Apereo, Inc. '
                            'Powered by CAS 5.2.4',
                            style: TextStyle(color: Colors.white, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
