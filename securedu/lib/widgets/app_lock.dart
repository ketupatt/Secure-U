import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_colors.dart';
import '../services/auth_service.dart';
import '../services/device_settings.dart';

/// Asks for a fingerprint when the app starts, but ONLY when:
///   1. a real user is signed in (not logged out, not a guest), and
///   2. that user turned on "Enable Biometric Login" in Profile & Settings.
/// Everyone else goes straight into the app.
class AppLock extends StatefulWidget {
  final Widget child;
  const AppLock({super.key, required this.child});

  @override
  State<AppLock> createState() => _AppLockState();
}

enum _Lock { checking, locked, open }

class _AppLockState extends State<AppLock> {
  late _Lock _state;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    final user = AuthService.instance.currentUser;
    if (user == null || user.isAnonymous) {
      _state = _Lock.open; // not signed in: no lock, no delay
    } else {
      _state = _Lock.checking;
      _start(user.id);
    }
  }

  Future<void> _start(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool('$userId.biometric') ?? false;
    if (!mounted) return;
    if (!enabled) {
      setState(() => _state = _Lock.open); // toggle is off: no lock
      return;
    }
    setState(() => _state = _Lock.locked);
    await _unlock();
  }

  Future<void> _unlock() async {
    if (_asking) return;
    _asking = true;
    final ok = await DeviceSettings.biometric();
    _asking = false;
    if (ok && mounted) setState(() => _state = _Lock.open);
  }

  Future<void> _usePassword() async {
    await AuthService.instance.signOut();
    if (mounted) setState(() => _state = _Lock.open); // AuthGate shows Login
  }

  @override
  Widget build(BuildContext context) {
    switch (_state) {
      case _Lock.open:
        return widget.child;
      case _Lock.checking:
        return const Scaffold(backgroundColor: Colors.white);
      case _Lock.locked:
        return Scaffold(
          backgroundColor: Colors.white,
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.fingerprint,
                      size: 80,
                      color: AppColors.teal,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'SecuredU is locked',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: _unlock,
                      child: const Text('Unlock'),
                    ),
                    const SizedBox(height: 4),
                    TextButton(
                      onPressed: _usePassword,
                      child: const Text('Log in with password instead'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
    }
  }
}
