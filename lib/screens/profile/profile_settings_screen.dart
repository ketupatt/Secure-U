import 'dart:convert';

import 'package:app_settings/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../../core/app_colors.dart';
import '../../core/legal_text.dart';
import '../../services/auth_service.dart';
import '../legal/legal_screen.dart';
import '../../services/device_settings.dart';
import '../../services/profile_service.dart';
import '../auth/auth_gate.dart';
import '../../widgets/auth_text_field.dart';
import 'profile_sheets.dart';

class ProfileSettingsScreen extends StatefulWidget {
  const ProfileSettingsScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => const ProfileSettingsScreen()));

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  // Dummy data, replaced by Supabase data once a user is logged in.
  String _name = 'Lyna Aznin';
  String _idNumber = '2314167';
  String _email = 'lynaaznin@live.iium.edu.my';
  String _phone = '0135789432';

  final Map<String, bool> _settings = {'location': true, 'notifications': true};
  SharedPreferences? _prefs;
  MemoryImage? _photo;
  bool _loggingOut = false;

  // Settings are kept separately for each account on this device.
  String _key(String k) =>
      '${AuthService.instance.currentUser?.id ?? 'preview'}.$k';

  @override
  void initState() {
    super.initState();
    _readUser();
    _loadPrefs();
    _loadRemote();
  }

  void _readUser() {
    final user = AuthService.instance.currentUser;
    if (user == null) return;
    final data = user.userMetadata ?? {};
    _name = data['full_name'] as String? ?? '';
    _idNumber = data['id_number'] as String? ?? '';
    _email = user.email ?? '';
    _phone = (data['phone'] as String? ?? '').replaceFirst('+60', '0');
  }

  Future<void> _loadRemote() async {
    if (AuthService.instance.currentUser == null) return;
    try {
      await Supabase.instance.client.auth.refreshSession();
      // The "profiles" table is the trusted source (auth metadata is editable).
      final p = await AuthService.instance.fetchProfile();
      if (!mounted) return;
      setState(() {
        _readUser();
        if (p != null) {
          _name = p['full_name'] as String? ?? _name;
          _idNumber = p['id_number'] as String? ?? '';
          _phone = (p['phone'] as String? ?? '').replaceFirst('+60', '0');
        }
      });
      final bytes = await ProfileService.downloadPhoto();
      if (mounted && bytes != null) {
        setState(() => _photo = MemoryImage(bytes));
      }
    } catch (_) {
      if (mounted) {
        showAuthSnack(context, 'Could not load your profile.', error: true);
      }
    }
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _prefs = prefs;
      for (final k in _settings.keys.toList()) {
        _settings[k] = prefs.getBool(_key(k)) ?? _settings[k]!;
      }
      // Dummy mode keeps the photo on the phone.
      final saved = prefs.getString(_key('photo'));
      if (AuthService.instance.currentUser == null && saved != null) {
        _photo = MemoryImage(base64Decode(saved));
      }
    });
  }

  Future<void> _toggle(String key, bool value) async {
    if (value) {
      var allowed = false;
      try {
        allowed = switch (key) {
          'location' => await DeviceSettings.location(),
          _ => await DeviceSettings.askNotifications(),
        };
        if (allowed && key == 'notifications') {
          await DeviceSettings.notify('SecuredU', 'Notifications are on.');
        }
      } catch (_) {
        allowed = false;
      }
      if (!mounted) return;
      if (!allowed) {
        if (key == 'notifications') {
          await AppSettings.openAppSettings(type: AppSettingsType.notification);
        } else {
          showAuthSnack(
            context,
            'Not allowed yet. Check phone settings, then try again.',
            error: true,
          );
        }
        return;
      }
    }
    setState(() {
      _settings[key] = value;
    });
    for (final e in _settings.entries) {
      await _prefs?.setBool(_key(e.key), e.value);
    }
  }

  Future<void> _changePhoto() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF5F5F5),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Profile photo',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              _card([
                for (final (value, icon, label) in [
                  (
                    'gallery',
                    Icons.photo_library_outlined,
                    'Choose from gallery',
                  ),
                  ('camera', Icons.photo_camera_outlined, 'Take a photo'),
                  if (_photo != null)
                    ('remove', Icons.delete_outline, 'Remove photo'),
                ]) ...[
                  if (value != 'gallery') _divider,
                  ListTile(
                    dense: true,
                    leading: Icon(
                      icon,
                      size: 20,
                      color: value == 'remove' ? AppColors.danger : _green,
                    ),
                    title: Text(label, style: const TextStyle(fontSize: 13)),
                    trailing: const Icon(Icons.chevron_right, size: 18),
                    onTap: () => Navigator.pop(sheet, value),
                  ),
                ],
              ]),
              _outlinedButton('Cancel', () => Navigator.pop(sheet)),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;

    try {
      if (choice == 'remove') {
        if (AuthService.instance.currentUser == null) {
          await _prefs?.remove(_key('photo'));
        } else {
          await ProfileService.removePhoto();
        }
        if (mounted) setState(() => _photo = null);
        return;
      }
      final file = await ImagePicker().pickImage(
        source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 80,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (AuthService.instance.currentUser == null) {
        await _prefs?.setString(_key('photo'), base64Encode(bytes));
      } else {
        await ProfileService.uploadPhoto(bytes, file.mimeType ?? 'image/jpeg');
      }
      if (!mounted) return;
      setState(() => _photo = MemoryImage(bytes));
      showAuthSnack(context, 'Photo saved');
    } catch (e) {
      debugPrint('Photo error: $e'); // shows the reason in the Run console
      if (mounted) {
        showAuthSnack(context, 'Could not update the photo.', error: true);
      }
    }
  }

  Future<void> _editProfile() async {
    final result = await showFormSheet<(String, String, bool)>(
      context,
      EditProfileSheet(name: _name, phone: _phone, email: _email),
    );
    if (result == null || !mounted) return;
    final (name, phone, passwordChanged) = result;
    setState(() {
      _name = name;
      _phone = phone;
    });
    showAuthSnack(
      context,
      passwordChanged ? 'Profile and password updated' : 'Profile updated',
    );
  }

  Future<void> _deleteAccount() async {
    final user = AuthService.instance.currentUser;
    if (user == null) {
      showAuthSnack(context, 'Preview mode: log in with a real account first.');
      return;
    }
    final uid = user.id;
    final done = await showFormSheet<bool>(
      context,
      DeleteAccountSheet(
        email: _email,
        needsPassword: user.appMetadata['provider'] == 'email',
      ),
    );
    if (done != true || !mounted) return;

    // Forget this account's settings on this phone.
    for (final k in (_prefs?.getKeys() ?? <String>{}).toList()) {
      if (k.startsWith('$uid.')) await _prefs?.remove(k);
    }
    if (!mounted) return;
    showAuthSnack(context, 'Your account has been deleted.');
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AuthGate()),
      (_) => false,
    );
  }

  Future<void> _logOut() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need to sign in again.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text(
              'Log out',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;

    final navigator = Navigator.of(context);
    setState(() => _loggingOut = true);
    try {
      await AuthService.instance.signOut();
      navigator.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const AuthGate()),
        (_) => false,
      );
    } catch (e) {
      if (mounted) {
        setState(() => _loggingOut = false);
        showAuthSnack(context, AuthService.friendlyError(e), error: true);
      }
    }
  }

  // ───────────────────────── pieces ─────────────────────────

  static const _green = Color(0xFF35736E);
  static const _line = Color(0xFFEAEAEA);
  static const _divider = Divider(height: 1, color: _line);

  Widget _profileCard() => _card([
    Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Row(
            children: [
              Semantics(
                button: true,
                label: 'Change profile photo',
                child: GestureDetector(
                  onTap: _changePhoto,
                  child: Stack(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: const Color(0xFFE5F1F1),
                        backgroundImage: _photo,
                        child: _photo == null
                            ? const Icon(Icons.person, color: _green)
                            : null,
                      ),
                      const Positioned(
                        right: 0,
                        bottom: 0,
                        child: CircleAvatar(
                          radius: 9,
                          backgroundColor: _green,
                          child: Icon(
                            Icons.photo_camera,
                            size: 11,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'ID $_idNumber',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.mutedText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _outlinedButton('Edit Profile', _editProfile),
        ],
      ),
    ),
  ]);

  Widget _outlinedButton(String label, VoidCallback? onPressed) => SizedBox(
    width: double.infinity,
    child: OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        side: const BorderSide(color: Color(0xFFC9CDD2)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: Text(label),
    ),
  );

  Widget _card(List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 14, 12, 6),
    child: Text(
      text,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
    ),
  );

  Widget _info(String label, String value) => ListTile(
    dense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
    title: Text(
      label,
      style: const TextStyle(fontSize: 11, color: AppColors.mutedText),
    ),
    subtitle: Text(
      value.isEmpty ? 'Not set' : value,
      style: const TextStyle(fontSize: 13, color: Colors.black),
    ),
  );

  Widget _switchRow(String label, String key) {
    final ready = _prefs != null;
    final value = _settings[key]!;
    return MergeSemantics(
      child: Semantics(
        toggled: value,
        child: ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          title: Text(label, style: const TextStyle(fontSize: 13)),
          onTap: ready ? () => _toggle(key, !value) : null,
          trailing: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 40, // length of the toggle
            height: 24, // height of the toggle
            padding: const EdgeInsets.symmetric(horizontal: 4),
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            decoration: BoxDecoration(
              color: value ? _green : const Color(0xFFCCCCCC),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Container(
              width: 16, // circle size
              height: 16,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _linkRow(String label, LegalType type) => ListTile(
    dense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
    title: Text(label, style: const TextStyle(fontSize: 13)),
    trailing: const Icon(Icons.chevron_right, size: 18, color: _green),
    onTap: () => LegalScreen.open(context, type),
  );

  @override
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 8,
        title: Row(
          children: [
            Image.asset(
              'assets/images/SecureU_logo.png',
              width: 32,
              height: 32,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
            const SizedBox(width: 8),
            const Text(
              'SecuredU',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              12,
              14,
              12,
              MediaQuery.of(context).padding.bottom + 16,
            ),
            children: [
              const Text(
                'Profile & Settings',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              _profileCard(),
              _card([
                _heading('Account'),
                _info('Email', _email),
                _divider,
                _info('Phone No', _phone),
              ]),
              _card([
                _heading('Settings'),
                _switchRow('Location Sharing', 'location'),
                _divider,
                _switchRow('Notifications', 'notifications'),
              ]),
              _card([
                _heading('About'),
                _linkRow('Privacy Policy', LegalType.privacy),
                _divider,
                _linkRow('Terms of Service', LegalType.terms),
                _divider,
                _linkRow('About Apps', LegalType.about),
              ]),
              ElevatedButton(
                onPressed: _loggingOut ? null : _logOut,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _green,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(_loggingOut ? 'Logging out…' : 'Log Out'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _deleteAccount,
                style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                child: const Text('Delete Account'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
