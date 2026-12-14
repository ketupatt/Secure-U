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

  /// DASHBOARD HOOK: call this from any button on the Student Dashboard.
  ///   onPressed: () => ProfileSettingsScreen.open(context)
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

  final Map<String, bool> _settings = {
    'biometric': false,
    'location': true,
    'sos_share': false,
    'notifications': true,
  };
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
          'biometric' => await DeviceSettings.biometric(),
          'location' => await DeviceSettings.location(),
          'sos_share' => await DeviceSettings.location(always: true),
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
      if (key == 'location' && !value) _settings['sos_share'] = false;
      if (key == 'sos_share' && value) _settings['location'] = true;
    });
    for (final e in _settings.entries) {
      await _prefs?.setBool(_key(e.key), e.value);
    }
  }

  Future<void> _changePhoto() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (value, icon, label) in [
              ('gallery', Icons.photo_library_outlined, 'Choose from gallery'),
              ('camera', Icons.photo_camera_outlined, 'Take a photo'),
              if (_photo != null)
                ('remove', Icons.delete_outline, 'Remove photo'),
            ])
              ListTile(
                leading: Icon(icon, color: AppColors.teal),
                title: Text(label),
                onTap: () => Navigator.pop(sheet, value),
              ),
          ],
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
    final result = await showFormSheet<(String, String)>(
      context,
      EditProfileSheet(name: _name, phone: _phone),
    );
    if (result == null || !mounted) return;
    final (name, phone) = result;
    setState(() {
      _name = name;
      _phone = phone;
    });
    showAuthSnack(context, 'Profile updated');
  }

  Future<void> _changePassword() async {
    final done = await showFormSheet<bool>(
      context,
      ChangePasswordSheet(email: _email),
    );
    if (done == true && mounted) showAuthSnack(context, 'Password updated');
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

  Widget _header() {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.white,
        image: DecorationImage(
          image: AssetImage('assets/images/header.png'),
          fit: BoxFit.cover,
          opacity: 0.5, // lower = more faded
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          child: Column(
            children: [
              Semantics(
                button: true,
                label: 'Change profile photo',
                child: GestureDetector(
                  onTap: _changePhoto,
                  child: Stack(
                    children: [
                      CircleAvatar(
                        radius: 48,
                        backgroundColor: Colors.white,
                        backgroundImage: _photo,
                        child: _photo == null
                            ? const Icon(
                                Icons.person,
                                size: 56,
                                color: AppColors.teal,
                              )
                            : null,
                      ),
                      const Positioned(
                        right: 0,
                        bottom: 0,
                        child: CircleAvatar(
                          radius: 14,
                          backgroundColor: AppColors.teal,
                          child: Icon(
                            Icons.photo_camera,
                            size: 15,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(_idNumber, style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _editProfile,
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.teal,
                  side: const BorderSide(color: AppColors.teal),
                  minimumSize: const Size(150, 40),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text('Edit Profile'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _box({required Widget child, VoidCallback? onTap}) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: Colors.white,
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(onTap: onTap, child: child),
    ),
  );

  Widget _info(String label, String value) => ListTile(
    dense: true,
    title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
    subtitle: Text(value.isEmpty ? 'Not set' : value),
  );

  Widget _row(IconData icon, String label, Widget trailing) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
          trailing,
        ],
      ),
    ),
  );

  Widget _switchRow(IconData icon, String label, String key) {
    final ready = _prefs != null;
    final value = _settings[key]!;
    return MergeSemantics(
      child: _box(
        onTap: ready ? () => _toggle(key, !value) : null,
        child: _row(
          icon,
          label,
          Switch(
            value: value,
            onChanged: ready ? (v) => _toggle(key, v) : null,
            thumbColor: const WidgetStatePropertyAll(Colors.white),
            // An invisible icon keeps the circle the same size when off and on.
            thumbIcon: const WidgetStatePropertyAll(
              Icon(Icons.circle, color: Colors.transparent),
            ),
            trackColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected)
                  ? const Color(0xFF66C466)
                  : const Color(0xFFCCCCCC),
            ),
            trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
          ),
        ),
      ),
    );
  }

  Widget _linkRow(IconData icon, String label, LegalType type) => _box(
    onTap: () => LegalScreen.open(context, type),
    child: _row(icon, label, const Icon(Icons.arrow_circle_right_outlined)),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              Stack(
                children: [
                  _header(),
                  if (Navigator.canPop(context))
                    const SafeArea(child: BackButton()),
                ],
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      _box(
                        child: Column(
                          children: [
                            _info('Email', _email),
                            _info('Phone No', _phone),
                            ListTile(
                              dense: true,
                              title: const Text(
                                'Password',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              subtitle: const Text('********'),
                              trailing: const Icon(Icons.edit, size: 18),
                              onTap: _changePassword,
                            ),
                          ],
                        ),
                      ),
                      _switchRow(
                        Icons.fingerprint,
                        'Enable Biometric Login',
                        'biometric',
                      ),
                      _switchRow(
                        Icons.near_me_outlined,
                        'Location Sharing',
                        'location',
                      ),
                      _switchRow(
                        Icons.share_outlined,
                        'Auto-share location when SOS triggered',
                        'sos_share',
                      ),
                      _switchRow(
                        Icons.notifications_none,
                        'Notifications',
                        'notifications',
                      ),
                      _linkRow(
                        Icons.privacy_tip_outlined,
                        'Privacy Policy',
                        LegalType.privacy,
                      ),
                      _linkRow(
                        Icons.description_outlined,
                        'Terms of Service',
                        LegalType.terms,
                      ),
                      _linkRow(
                        Icons.info_outline,
                        'About Apps',
                        LegalType.about,
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _loggingOut ? null : _logOut,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  _loggingOut ? 'Logging out…' : 'Log Out',
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12), // gap between the buttons
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _deleteAccount,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.danger,
                                foregroundColor: Colors.white,
                              ),
                              child: const FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('Delete Account'),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
