import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_colors.dart';
import '../core/legal_text.dart';
import '../screens/legal/legal_screen.dart';

/// Asks the user to agree to the Privacy Policy and Terms of Service.
class ConsentDialog {
  static const _key = 'consent_at';

  /// Returns true when the user has agreed. [force] always asks again.
  static Future<bool> ensure(BuildContext context, {bool force = false}) async {
    final prefs = await SharedPreferences.getInstance();
    if (!force && prefs.getString(_key) != null) return true;
    if (!context.mounted) return false;
    final ok =
        await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (_) => const _ConsentBody(),
        ) ??
        false;
    if (ok) {
      await prefs.setString(_key, DateTime.now().toUtc().toIso8601String());
    }
    return ok;
  }

  /// When the user agreed (UTC), to save with their account.
  static Future<String?> acceptedAt() async =>
      (await SharedPreferences.getInstance()).getString(_key);
}

class _ConsentBody extends StatefulWidget {
  const _ConsentBody();

  @override
  State<_ConsentBody> createState() => _ConsentBodyState();
}

class _ConsentBodyState extends State<_ConsentBody> {
  bool _agreed = false;

  String _t(bool ms, String en, String bm) => ms ? bm : en;

  /// One document in its own tappable box.
  Widget _docCard(bool ms, IconData icon, String title, LegalType type) {
    return Material(
      color: const Color(0xFFF1F8F7),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.teal),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => LegalScreen.open(context, type),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.teal,
                child: Icon(icon, size: 18, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _t(ms, 'Tap to read', 'Ketik untuk membaca'),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.mutedText,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.teal),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: legalMalay,
      builder: (context, ms, _) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        contentPadding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const LanguageToggle(),
                const SizedBox(height: 16),
                Text(
                  _t(
                    ms,
                    'To create your account, please read and agree to:',
                    'Untuk membuat akaun anda, sila baca dan bersetuju dengan:',
                  ),
                  style: const TextStyle(fontSize: 14, height: 1.4),
                ),
                const SizedBox(height: 12),
                _docCard(
                  ms,
                  Icons.privacy_tip_outlined,
                  _t(ms, 'Privacy Policy', 'Dasar Privasi'),
                  LegalType.privacy,
                ),
                const SizedBox(height: 10),
                _docCard(
                  ms,
                  Icons.description_outlined,
                  _t(ms, 'Terms of Service', 'Syarat Perkhidmatan'),
                  LegalType.terms,
                ),
                const SizedBox(height: 16),
                Material(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: _agreed ? AppColors.teal : AppColors.border,
                      width: _agreed ? 1.6 : 1,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _agreed = !_agreed),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 6, 12, 6),
                      child: Row(
                        children: [
                          Checkbox(
                            value: _agreed,
                            activeColor: AppColors.teal,
                            onChanged: (v) =>
                                setState(() => _agreed = v ?? false),
                          ),
                          Expanded(
                            child: Text(
                              _t(
                                ms,
                                'I have read and agree to the Privacy Policy '
                                    'and Terms of Service.',
                                'Saya telah membaca dan bersetuju dengan '
                                    'Dasar Privasi dan Syarat Perkhidmatan.',
                              ),
                              style: const TextStyle(fontSize: 13, height: 1.4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context, false),
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size.fromHeight(46),
                          backgroundColor: AppColors.danger, // red
                          foregroundColor: Colors.white, // white text
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(_t(ms, 'Cancel', 'Batal')),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _agreed
                            ? () => Navigator.pop(context, true)
                            : null,
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size.fromHeight(46),
                          backgroundColor: AppColors.gold,
                          disabledBackgroundColor: Colors.black12,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        child: Text(
                          _t(ms, 'Agree & continue', 'Setuju & teruskan'),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
