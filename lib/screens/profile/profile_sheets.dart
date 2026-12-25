import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../services/profile_service.dart';
import '../../widgets/auth_text_field.dart';

Future<T?> showFormSheet<T>(BuildContext context, Widget child) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: const Color(0xFFF5F5F5),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          12,
          0,
          12,
          MediaQuery.viewInsetsOf(context).bottom + 16,
        ),
        child: child,
      ),
    );

class EditProfileSheet extends StatefulWidget {
  final String name;
  final String phone;
  final String email;
  const EditProfileSheet({
    super.key,
    required this.name,
    required this.phone,
    required this.email,
  });

  @override
  State<EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<EditProfileSheet> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.name);
  late final _phone = TextEditingController(text: widget.phone);
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;
  String? _error;
  bool _showPassword = false;

  // Password is only changed when one of its fields is filled in.
  bool get _changingPassword =>
      _current.text.isNotEmpty ||
      _next.text.isNotEmpty ||
      _confirm.text.isNotEmpty;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_loading || !_form.currentState!.validate()) return;
    final name = _name.text.trim();
    var digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('60')) digits = digits.substring(2);
    if (digits.startsWith('0')) digits = digits.substring(1);

    final changePassword = _changingPassword;
    var passwordSaved = false;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (AuthService.instance.currentUser != null) {
        if (changePassword) {
          // Confirms the current password before changing it.
          await AuthService.instance.signIn(
            email: widget.email,
            password: _current.text,
          );
          await AuthService.instance.updatePassword(
            _next.text,
            currentPassword: _current.text,
          );
          passwordSaved = true;
          _current.clear();
          _next.clear();
          _confirm.clear();
        }
        await AuthService.instance.updateProfile(
          fullName: name,
          phone: '+60$digits',
        );
      }
      if (mounted) {
        Navigator.pop(context, (name, '0$digits', changePassword));
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          final message = AuthService.friendlyError(e);
          _error = passwordSaved
              ? 'Password updated, but your profile was not saved. $message'
              : message;
        });
      }
    }
  }

  void _togglePassword() => setState(() {
    _showPassword = !_showPassword;
    if (!_showPassword) {
      _current.clear();
      _next.clear();
      _confirm.clear();
      _error = null;
    }
  });

  Widget _card(List<Widget> children) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFEAEAEA)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF35736E);
    const heading = TextStyle(fontSize: 14, fontWeight: FontWeight.w800);

    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Edit Profile',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Close',
                onPressed: _loading ? null : () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _card([
            const Text('Personal details', style: heading),
            const SizedBox(height: 12),
            _SheetField(
              controller: _name,
              label: 'Full Name',
              hint: 'Enter your full name',
              validator: (v) => Validators.required(v, 'Full name'),
            ),
            const SizedBox(height: 12),
            _SheetField(
              controller: _phone,
              label: 'Phone No',
              hint: '0123456789',
              keyboardType: TextInputType.phone,
              validator: (v) {
                var d = (v ?? '').replaceAll(RegExp(r'\D'), '');
                if (d.startsWith('60')) d = d.substring(2);
                if (d.startsWith('0')) d = d.substring(1);
                return d.length < 8 || d.length > 10
                    ? 'Enter a valid phone number'
                    : null;
              },
            ),
          ]),
          _card([
            InkWell(
              onTap: _loading ? null : _togglePassword,
              child: Row(
                children: [
                  const Expanded(
                    child: Text('Change password', style: heading),
                  ),
                  Icon(
                    _showPassword ? Icons.expand_less : Icons.expand_more,
                    color: green,
                  ),
                ],
              ),
            ),
            if (_showPassword) ...[
              const SizedBox(height: 12),
              _SheetField(
                controller: _current,
                label: 'Current Password',
                hint: 'Enter current password',
                secret: true,
                validator: (v) => _changingPassword
                    ? Validators.required(v, 'Current password')
                    : null,
              ),
              const SizedBox(height: 12),
              _SheetField(
                controller: _next,
                label: 'New Password',
                hint: 'Enter new password',
                secret: true,
                validator: (v) =>
                    _changingPassword ? Validators.password(v) : null,
              ),
              const SizedBox(height: 12),
              _SheetField(
                controller: _confirm,
                label: 'Confirm New Password',
                hint: 'Re-enter new password',
                secret: true,
                validator: (v) => _changingPassword && v != _next.text
                    ? 'Passwords do not match'
                    : null,
              ),
            ],
          ]),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(_error!, style: const TextStyle(color: Colors.red)),
            ),
          ElevatedButton(
            onPressed: _loading ? null : _save,
            style: ElevatedButton.styleFrom(
              backgroundColor: green,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(_loading ? 'Saving…' : 'Save changes'),
          ),
        ],
      ),
    );
  }
}

class _SheetField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final bool secret;
  final TextInputType? keyboardType;
  final String? Function(String?) validator;

  const _SheetField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.validator,
    this.secret = false,
    this.keyboardType,
  });

  @override
  State<_SheetField> createState() => _SheetFieldState();
}

class _SheetFieldState extends State<_SheetField> {
  late bool _hidden = widget.secret;

  OutlineInputBorder _border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: BorderSide(color: color),
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
        ),
        const SizedBox(height: 4),
        TextFormField(
          controller: widget.controller,
          obscureText: _hidden,
          keyboardType: widget.keyboardType,
          validator: widget.validator,
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            hintText: widget.hint,
            hintStyle: const TextStyle(fontSize: 13, color: Colors.black38),
            isDense: true,
            contentPadding: const EdgeInsets.all(12),
            enabledBorder: _border(const Color(0xFFC9CDD2)),
            focusedBorder: _border(const Color(0xFF35736E)),
            errorBorder: _border(const Color(0xFFB00000)),
            focusedErrorBorder: _border(const Color(0xFFB00000)),
            suffixIcon: widget.secret
                ? IconButton(
                    icon: Icon(
                      _hidden ? Icons.visibility_off : Icons.visibility,
                      size: 18,
                    ),
                    tooltip: _hidden ? 'Show password' : 'Hide password',
                    onPressed: () => setState(() => _hidden = !_hidden),
                  )
                : null,
          ),
        ),
      ],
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
