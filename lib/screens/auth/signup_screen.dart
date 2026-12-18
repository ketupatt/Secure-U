import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthChangeEvent;

import '../../core/app_colors.dart';
import '../../services/auth_service.dart';
import '../../widgets/auth_text_field.dart';
import '../../widgets/consent_dialog.dart';
import '../../widgets/social_sign_in.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _form1 = GlobalKey<FormState>();
  final _form2 = GlobalKey<FormState>();

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _matric = TextEditingController(); // matric number or staff ID
  final _password = TextEditingController();
  final _phone = TextEditingController();

  int _step = 0; // 0 = Step 1 of 2, 1 = Step 2 of 2
  String _userType = 'student'; // 'student' (Student/Staff tab) or 'public'
  String _iiumRole = 'student'; // dropdown: 'student' or 'staff'
  bool _hidePassword = true;
  bool _loading = false;

  static final RegExp _iiumEmail = RegExp(
    r'^[\w.+-]+@(live\.)?iium\.edu\.my$',
    caseSensitive: false,
  );

  StreamSubscription? _authSub;

  @override
  void initState() {
    super.initState();
    // After Google sign-in, close this page so the dashboard shows.
    _authSub = AuthService.instance.authChanges.listen((state) {
      if (state.event == AuthChangeEvent.signedIn && mounted) {
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _authSub?.cancel();
    for (final c in [_name, _email, _matric, _password, _phone]) {
      c.dispose();
    }
    super.dispose();
  }

  void _next() {
    FocusScope.of(context).unfocus();
    if (!_form1.currentState!.validate()) return;
    setState(() => _step = 1);
  }

  Future<void> _signUp() async {
    FocusScope.of(context).unfocus();
    if (!_form2.currentState!.validate()) return;

    // Ask the user to agree to the Privacy Policy and Terms of Service.
    final agreed = await ConsentDialog.ensure(context, force: true);
    if (!agreed || !mounted) return;
    final consentAt = await ConsentDialog.acceptedAt();

    var digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('0')) digits = digits.substring(1);

    setState(() => _loading = true);
    try {
      final res = await AuthService.instance.signUp(
        // 'public', or 'student' / 'staff' from the dropdown.
        userType: _userType == 'public' ? 'public' : _iiumRole,
        fullName: _name.text,
        idNumber: _userType == 'student' ? _matric.text : '',
        email: _email.text,
        consentAt: consentAt,
        password: _password.text,
        phone: '+60$digits',
      );
      if (!mounted) return;

      if (res.session != null) {
        // Email confirmation OFF: already logged in, AuthGate opens dashboard.
        Navigator.of(context).popUntil((r) => r.isFirst);
      } else {
        await showDialog<void>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Check your email'),
            content: Text(
              'We sent a confirmation link to '
              '${_email.text.trim()}. Open it, then log in.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        if (mounted) Navigator.pop(context); // back to Login
      }
    } catch (e) {
      if (mounted) {
        showAuthSnack(context, AuthService.friendlyError(e), error: true);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  static const double _fieldHeight = 44;

  // One text style for every field so all of them render at the same height.
  static const TextStyle _inputStyle = TextStyle(
    fontSize: 14,
    color: Colors.black,
  );

  OutlineInputBorder _border(Color c, [double w = 1.2]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: c, width: w),
  );

  InputDecoration _decoration(
    String hint, {
    Widget? suffix,
    Widget? prefix,
    BoxConstraints? prefixConstraints,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.black38, fontSize: 12),
      suffixIcon: suffix,
      prefixIcon: prefix,
      prefixIconConstraints: prefixConstraints,
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      constraints: const BoxConstraints(minHeight: _fieldHeight),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      enabledBorder: _border(AppColors.teal),
      focusedBorder: _border(AppColors.teal, 1.8),
      errorBorder: _border(AppColors.danger),
      focusedErrorBorder: _border(AppColors.danger, 1.8),
    );
  }

  Widget _typeSelector() {
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<String>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: 'student', label: Text('Student/Staff')),
          ButtonSegment(value: 'public', label: Text('Public')),
        ],
        selected: {_userType},
        onSelectionChanged: (s) => setState(() => _userType = s.first),
        style: ButtonStyle(
          side: const WidgetStatePropertyAll(BorderSide(color: AppColors.teal)),
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? AppColors.teal
                : Colors.white,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? Colors.white
                : AppColors.teal,
          ),
        ),
      ),
    );
  }

  Widget _roleDropdown() {
    return DropdownButtonFormField<String>(
      initialValue: _iiumRole,
      isExpanded: true,
      icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.teal),
      style: _inputStyle,
      decoration: _decoration('Select Student or Staff'),
      itemHeight:
          null, // let the dropdown shrink to the same height as other fields
      items: const [
        DropdownMenuItem(value: 'student', child: Text('Student')),
        DropdownMenuItem(value: 'staff', child: Text('Staff')),
      ],
      onChanged: (v) {
        if (v == null || v == _iiumRole) return;
        setState(() {
          _iiumRole = v;
          _matric.clear(); // matric number and staff ID are different
        });
      },
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8, left: 4),
    child: Text(
      text,
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
    ),
  );

  Widget _header() {
    return Column(
      children: [
        Image.asset(
          'assets/images/SecureU_logo.png',
          height: 90,
          errorBuilder: (_, _, _) =>
              const Icon(Icons.shield, size: 80, color: AppColors.teal),
        ),
        const SizedBox(height: 12),
        const Text(
          'Welcome to\nSecuredU',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w800,
            height: 1.15,
            color: AppColors.teal,
          ),
        ),
        const SizedBox(height: 26),
        Text(
          _step == 0
              ? 'Step 1 of 2 : Personal Information'
              : 'Step 2 of 2 : Account Security',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Widget _stepOne() {
    final isStudent = _userType == 'student'; // Student/Staff tab
    final isStaff = isStudent && _iiumRole == 'staff';

    return Form(
      key: _form1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _typeSelector(),
          if (isStudent) ...[
            const SizedBox(height: 18),
            _label('I am a'),
            _roleDropdown(),
          ],
          const SizedBox(height: 18),
          _label('Full Name'),
          TextFormField(
            controller: _name,
            textInputAction: TextInputAction.next,
            textCapitalization: TextCapitalization.words,
            style: _inputStyle,
            decoration: _decoration('Enter your full name'),
            validator: (v) => (v == null || v.trim().isEmpty)
                ? 'Full name is required'
                : null,
          ),
          const SizedBox(height: 18),
          _label(isStudent ? 'IIUM Email' : 'Email'),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: isStudent
                ? TextInputAction.next
                : TextInputAction.done,
            style: _inputStyle,
            decoration: _decoration(
              isStudent
                  ? (isStaff
                        ? 'example@iium.edu.my'
                        : 'example@live.iium.edu.my')
                  : 'Enter your email',
            ),
            validator: (v) {
              if (!isStudent) {
                final err = Validators.email(v);
                if (err != null) return err;
                if (_iiumEmail.hasMatch(v!.trim())) {
                  return 'IIUM emails must use the Student/Staff tab';
                }
                return null;
              }
              if (v == null || v.trim().isEmpty) return 'Email is required';
              if (!_iiumEmail.hasMatch(v.trim())) {
                return 'Use your IIUM email';
              }
              final isLive = v.trim().toLowerCase().endsWith(
                '@live.iium.edu.my',
              );
              if (isStaff && isLive) {
                return 'Staff must use an @iium.edu.my email';
              }
              if (!isStaff && !isLive) {
                return 'Students must use an @live.iium.edu.my email';
              }
              return null;
            },
          ),
          if (isStudent) ...[
            const SizedBox(height: 18),
            _label(isStaff ? 'Staff ID' : 'Matric Number'),
            TextFormField(
              controller: _matric,
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _next(),
              style: _inputStyle,
              decoration: _decoration(
                isStaff ? 'Enter your staff ID' : 'Enter your matric number',
              ),
              validator: (v) => Validators.required(
                v,
                isStaff ? 'Staff ID' : 'Matric number',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _stepTwo() {
    return Form(
      key: _form2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label('Create Password'),
          TextFormField(
            controller: _password,
            obscureText: _hidePassword,
            textInputAction: TextInputAction.next,
            style: _inputStyle,
            decoration: _decoration(
              'Create your password',
              suffix: IconButton(
                icon: Icon(
                  _hidePassword ? Icons.visibility_off : Icons.visibility,
                  color: AppColors.teal,
                  size: 20,
                ),
                onPressed: () => setState(() => _hidePassword = !_hidePassword),
              ),
            ),
            validator: (v) {
              if (v == null || v.isEmpty) return 'Password is required';
              if (v.length < 8 ||
                  !RegExp(r'[A-Za-z]').hasMatch(v) ||
                  !RegExp(r'\d').hasMatch(v)) {
                return 'Use at least 8 characters with letters & numbers.';
              }
              return null;
            },
          ),
          const Padding(
            padding: EdgeInsets.only(top: 8, left: 4),
            child: Text(
              'Use at least 8 characters with letters & numbers.',
              style: TextStyle(color: AppColors.teal, fontSize: 12),
            ),
          ),
          const SizedBox(height: 20),
          _label('Phone Number'),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _signUp(),
            style: _inputStyle,
            decoration: _decoration(
              'Enter your phone number',
              prefixConstraints: const BoxConstraints(
                minWidth: 56,
                minHeight: _fieldHeight,
              ),
              prefix: Container(
                width: 56,
                height: _fieldHeight,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppColors.teal,
                  borderRadius: BorderRadius.horizontal(
                    left: Radius.circular(11),
                  ),
                ),
                child: const Text(
                  '+60',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
            validator: (v) {
              var d = (v ?? '').replaceAll(RegExp(r'\D'), '');
              if (d.startsWith('0')) d = d.substring(1);
              if (d.isEmpty) return 'Phone number is required';
              if (d.length < 8 || d.length > 10) {
                return 'Enter a valid phone number';
              }
              return null;
            },
          ),
        ],
      ),
    );
  }

  Widget _mainButton() {
    final isFirst = _step == 0;
    return SizedBox(
      height: 46,
      child: ElevatedButton(
        onPressed: _loading ? null : (isFirst ? _next : _signUp),
        style: ElevatedButton.styleFrom(
          backgroundColor: isFirst ? AppColors.teal : AppColors.gold,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          elevation: 3,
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
            : Text(isFirst ? 'Next' : 'Sign Up'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // On step 2, the back button returns to step 1 instead of leaving.
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _step = 0);
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 24),
                      _header(),
                      const SizedBox(height: 26),
                      _step == 0 ? _stepOne() : _stepTwo(),
                      const SizedBox(height: 24),
                      _mainButton(),
                      if (_step == 0 && _userType == 'public') ...[
                        const SizedBox(height: 16),
                        const OrDivider(),
                        const SizedBox(height: 16),
                        const GoogleButton(),
                      ],
                      const SizedBox(height: 28),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            'Already have an account? ',
                            style: TextStyle(fontWeight: FontWeight.w500),
                          ),
                          LinkText(
                            'Login',
                            onTap: _loading
                                ? null
                                : () => Navigator.pop(context),
                            style: const TextStyle(
                              color: AppColors.teal,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                    ],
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
