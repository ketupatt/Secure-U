import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../services/profile_service.dart';
import '../../widgets/auth_text_field.dart';

Future<T?> showFormSheet<T>(BuildContext context, Widget child) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true, // lets the sheet move above the keyboard
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: child,
      ),
    );

class EditProfileSheet extends StatefulWidget {
  final String name;
  final String phone;
  const EditProfileSheet({super.key, required this.name, required this.phone});

  @override
  State<EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<EditProfileSheet> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.name);
  late final _phone = TextEditingController(text: widget.phone);
  bool _loading = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_loading || !_form.currentState!.validate()) return;
    final name = _name.text.trim();
    var digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('60')) digits = digits.substring(2);
    if (digits.startsWith('0')) digits = digits.substring(1);

    setState(() => _loading = true);
    try {
      if (AuthService.instance.currentUser != null) {
        await AuthService.instance.updateProfile(
          fullName: name,
          phone: '+60$digits',
        );
      }
      if (mounted) Navigator.pop(context, (name, '0$digits'));
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        showAuthSnack(context, AuthService.friendlyError(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthTextField(
            controller: _name,
            label: 'Full Name',
            hint: 'Enter your full name',
            icon: Icons.person_outline,
            validator: (v) => Validators.required(v, 'Full name'),
          ),
          const SizedBox(height: 14),
          AuthTextField(
            controller: _phone,
            label: 'Phone No',
            hint: '0123456789',
            icon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
            onFieldSubmitted: (_) => _save(),
            // Same rule as the database: +60 followed by 8-10 digits.
            validator: (v) {
              var d = (v ?? '').replaceAll(RegExp(r'\D'), '');
              if (d.startsWith('60')) d = d.substring(2);
              if (d.startsWith('0')) d = d.substring(1);
              return d.length < 8 || d.length > 10
                  ? 'Enter a valid phone number'
                  : null;
            },
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _loading ? null : _save,
            child: Text(_loading ? 'Saving…' : 'Save changes'),
          ),
        ],
      ),
    );
  }
}

class ChangePasswordSheet extends StatefulWidget {
  final String email;
  const ChangePasswordSheet({super.key, required this.email});

  @override
  State<ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<ChangePasswordSheet> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_loading || !_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (AuthService.instance.currentUser != null) {
        // Confirms the current password before changing it.
        await AuthService.instance.signIn(
          email: widget.email,
          password: _current.text,
        );
        await AuthService.instance.updatePassword(_next.text);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = AuthService.friendlyError(e);
        });
      }
    }
  }

  Widget _field(
    TextEditingController c,
    String label,
    String? Function(String?) validator,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: AuthTextField(
      controller: c,
      label: label,
      hint: label,
      icon: Icons.lock_outline,
      obscure: true,
      validator: validator,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _field(
            _current,
            'Current Password',
            (v) => Validators.required(v, 'Current password'),
          ),
          _field(_next, 'New Password', Validators.password),
          _field(
            _confirm,
            'Confirm New Password',
            (v) => v != _next.text ? 'Passwords do not match' : null,
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(_error!, style: const TextStyle(color: Colors.red)),
            ),
          ElevatedButton(
            onPressed: _loading ? null : _save,
            child: Text(_loading ? 'Saving…' : 'Update Password'),
          ),
        ],
      ),
    );
  }
}

class DeleteAccountSheet extends StatefulWidget {
  final String email;
  final bool needsPassword; // email and password accounts only
  const DeleteAccountSheet({
    super.key,
    required this.email,
    required this.needsPassword,
  });

  @override
  State<DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends State<DeleteAccountSheet> {
  final _confirm = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  String? _error;

  bool get _ready =>
      _confirm.text == 'DELETE' &&
      (!widget.needsPassword || _password.text.isNotEmpty);

  @override
  void initState() {
    super.initState();
    _confirm.addListener(() => setState(() {}));
    _password.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _confirm.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (!_ready || _loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (widget.needsPassword) {
        // Checks the password before deleting.
        await AuthService.instance.signIn(
          email: widget.email,
          password: _password.text,
        );
      }
      await ProfileService.deleteAccount();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = AuthService.friendlyError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Delete your account?',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        const Text(
          '• Your login, profile details and photo are deleted.\n'
          '• Reports you already sent are kept without your name or contact '
          'details, so the cases can be completed.\n'
          '• This cannot be undone.',
          style: TextStyle(fontSize: 13, height: 1.5),
        ),
        const SizedBox(height: 16),
        AuthTextField(
          controller: _confirm,
          label: 'Type DELETE to confirm',
          hint: 'DELETE',
          icon: Icons.warning_amber_rounded,
        ),
        if (widget.needsPassword) ...[
          const SizedBox(height: 14),
          AuthTextField(
            controller: _password,
            label: 'Your Password',
            hint: 'Enter your password',
            icon: Icons.lock_outline,
            obscure: true,
          ),
        ],
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(_error!, style: const TextStyle(color: Colors.red)),
          ),
        const SizedBox(height: 20),
        ElevatedButton(
          onPressed: _ready && !_loading ? _delete : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFB00000),
            disabledBackgroundColor: Colors.black12,
          ),
          child: Text(_loading ? 'Deleting…' : 'Delete my account'),
        ),
        TextButton(
          onPressed: _loading ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
