import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  static const String redirectUrl = 'io.supabase.secureu://login-callback/';

  /// Where Google and email links send the user back to.
  /// Web returns to the website, phones open the app.
  static String get _returnUrl => kIsWeb ? Uri.base.origin : redirectUrl;

  SupabaseClient get _client => Supabase.instance.client;

  User? get currentUser => _client.auth.currentUser;
  Session? get currentSession => _client.auth.currentSession;
  Stream<AuthState> get authChanges => _client.auth.onAuthStateChange;

  /// True from the moment a password-reset link is opened until the user
  /// finishes (or cancels). Kept here instead of inside AuthGate so the event
  /// is not lost when the link cold-starts the app before AuthGate exists.
  static final ValueNotifier<bool> recovering = ValueNotifier(false);
  StreamSubscription<AuthState>? _recoverySub;

  /// Call once, right after Supabase.initialize().
  void startListening() {
    _recoverySub ??= _client.auth.onAuthStateChange.listen((state) {
      debugPrint('AUTH EVENT: ${state.event}');
      if (state.event == AuthChangeEvent.passwordRecovery) {
        recovering.value = true;
      } else if (state.event == AuthChangeEvent.signedOut) {
        recovering.value = false;
      }
    }, onError: (e) => debugPrint('AUTH ERROR: $e'));
  }

  Future<AuthResponse> signUp({
    required String userType, // 'student', 'staff' or 'public'
    required String fullName,
    required String idNumber, // matric number or staff ID
    required String email,
    required String password,
    String? phone,
    String? consentAt, // when the user accepted the policy and terms
  }) async {
    final res = await _client.auth.signUp(
      email: email.trim(),
      password: password,
      emailRedirectTo: _returnUrl,
      data: {
        'user_type': userType,
        'full_name': fullName.trim(),
        'id_number': idNumber.trim(),
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        'consent_at': ?consentAt,
      },
    );
    // If "Confirm email" were ever switched off in the dashboard, Supabase
    // would return a live session for an UNVERIFIED address. Never keep it.
    if (res.session != null && res.user?.emailConfirmedAt == null) {
      await _client.auth.signOut();
      return AuthResponse(user: res.user);
    }
    return res;
  }

  /// Sends the verification email again (used when login says "not confirmed").
  Future<ResendResponse> resendVerification(String email) {
    return _client.auth.resend(
      type: OtpType.signup,
      email: email.trim(),
      emailRedirectTo: _returnUrl,
    );
  }

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    final res = await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    // Second line of defence: an unverified email account never stays logged in.
    final u = res.user;
    if (u != null && !u.isAnonymous && u.emailConfirmedAt == null) {
      await _client.auth.signOut();
      throw const AuthException('Email not confirmed');
    }
    return res;
  }

  /// Visitors: a hidden account with no password.
  Future<AuthResponse> signInAsGuest() => _client.auth.signInAnonymously();

  bool get isGuest => currentUser?.isAnonymous ?? false;

  Future<void> sendPasswordReset(String email) {
    return _client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: _returnUrl,
    );
  }

  Future<UserResponse> updatePassword(
    String newPassword, {
    String? currentPassword,
  }) {
    return _client.auth.updateUser(
      UserAttributes(password: newPassword, currentPassword: currentPassword),
    );
  }

  /// The trusted copy of the profile (table "profiles", protected by RLS).
  Future<Map<String, dynamic>?> fetchProfile() {
    final uid = currentUser?.id;
    if (uid == null) return Future.value(null);
    return _client
        .from('profiles')
        .select('user_type, full_name, id_number, email, phone')
        .eq('id', uid)
        .maybeSingle();
  }

  /// Saves to the validated "profiles" table first (the database rejects bad
  /// names / phone numbers), then mirrors to the auth metadata for display.
  Future<UserResponse> updateProfile({
    required String fullName,
    required String phone,
  }) async {
    final uid = currentUser!.id;
    await _client
        .from('profiles')
        .update({'full_name': fullName.trim(), 'phone': phone})
        .eq('id', uid);
    return _client.auth.updateUser(
      UserAttributes(data: {'full_name': fullName.trim(), 'phone': phone}),
    );
  }

  // Google client IDs come from .env (see .env.example). If the web client ID
  // is empty, the old browser sign-in is used, so the app still works.
  static const String _googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
  );
  static const String _googleIosClientId = String.fromEnvironment(
    'GOOGLE_IOS_CLIENT_ID',
  );
  static bool _googleReady = false;

  /// Returns true when signed in, false when the user closed the account list.
  Future<bool> signInWithGoogle() async {
    final onPhone =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    if (_googleWebClientId.isEmpty || !onPhone) {
      return _signInWithGoogleBrowser();
    }

    // Native account list, inside the app (no browser).
    final google = GoogleSignIn.instance;
    if (!_googleReady) {
      await google.initialize(
        serverClientId: _googleWebClientId,
        clientId: _googleIosClientId.isEmpty ? null : _googleIosClientId,
      );
      _googleReady = true;
    }

    final GoogleSignInAccount account;
    try {
      account = await google.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return false;
      rethrow;
    }

    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw const AuthException('No ID token received from Google.');
    }

    const scopes = ['email', 'profile'];
    final authorization =
        await account.authorizationClient.authorizationForScopes(scopes) ??
        await account.authorizationClient.authorizeScopes(scopes);

    await _client.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: authorization.accessToken,
    );
    return true;
  }

  /// Old way: opens Google's page in the browser, then returns via redirectUrl.
  Future<bool> _signInWithGoogleBrowser() {
    return _client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: _returnUrl,
      // Always show Google's "Choose an account" list.
      queryParams: {'prompt': 'select_account'},
    );
  }

  Future<void> signOut() => _client.auth.signOut();

  static String friendlyError(Object error) {
    if (error is AuthException) {
      final msg = error.message.toLowerCase();
      if (msg.contains('invalid login credentials')) {
        return 'Incorrect email or password.';
      }
      if (msg.contains('email not confirmed')) {
        return 'Please confirm your email first. Check your inbox.';
      }
      if (msg.contains('already registered') ||
          msg.contains('already exists')) {
        return 'An account with this email already exists.';
      }
      if (msg.contains('failed login attempts')) {
        return error.message; // lockout message from the database hook
      }
      if (msg.contains('weak') || msg.contains('password should')) {
        return error.message;
      }
      if (msg.contains('rate limit') || msg.contains('too many')) {
        return 'Too many attempts. Please wait a moment and try again.';
      }
      if (msg.contains('database error saving new user')) {
        return 'This email or account type is not allowed. Use your @live.iium.edu.my email for Student/Staff.';
      }
      return error.message;
    }
    if (error is GoogleSignInException) {
      return 'Google sign-in failed. Please try again.';
    }
    if (error is PostgrestException) {
      // P0001 = a rule written in our own database triggers (safe to show).
      if (error.code == 'P0001') return error.message;
      if (error.code == '23514' || error.code == '23503') {
        return 'Some details are not valid. Please check and try again.';
      }
      if (error.code == '42501') return 'You are not allowed to do that.';
    }
    final text = error.toString().toLowerCase();
    if (text.contains('socketexception') ||
        text.contains('failed host lookup')) {
      return 'No internet connection. Please check your network.';
    }
    return 'Something went wrong. Please try again.';
  }
}
